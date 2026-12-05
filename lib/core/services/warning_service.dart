import 'dart:math';

import 'package:dio/dio.dart';

import '../models/danger_zone.dart';
import '../models/warning_source.dart';
import '../network/network_policy.dart';

/// Ergebnis eines Sync-Laufs über mehrere amtliche Feeds.
///
/// Teilausfälle werden nicht verschwiegen: Wenn KATWARN antwortet und DWD
/// nicht, ist die Lage unvollständig — der Nutzer erfährt das über
/// [failedSources], statt eine lückenhafte Karte für vollständig zu halten.
class WarningFetchResult {
  final List<DangerZone> zones;
  final List<WarningSource> reachedSources;
  final List<WarningSource> failedSources;

  const WarningFetchResult({
    required this.zones,
    required this.reachedSources,
    required this.failedSources,
  });

  bool get isComplete => failedSources.isEmpty;
}

/// Lädt Bevölkerungsschutz-Warnungen von allen Feeds des BBK-Aggregators.
///
/// Phase 1 des Konzepts verlangt „NINA-API + KATWARN anbinden" — beide liegen
/// hinter derselben api31, zusammen mit BIWAPP, DWD, Hochwasserportal und
/// Polizeimeldungen. Sie werden deshalb alle über denselben Weg geladen.
class WarningService {
  static const _baseUrl = 'https://${NetworkPolicy.warningHost}/api31';

  /// Jede Warnung braucht einen eigenen GeoJSON-Request. An einem Sturmtag
  /// stehen mehrere hundert DWD-Warnungen an — ohne Deckel wären das
  /// ebenso viele parallele Verbindungen.
  static const _maxParallelRequests = 6;

  final Dio dio;
  final List<WarningSource> sources;

  WarningService({Dio? dio, List<WarningSource>? sources})
      : dio = dio ?? createSafeDio(),
        sources = sources ?? WarningSource.values;

  /// Gibt `null` zurück, wenn **keine** Quelle geantwortet hat — der Aufrufer
  /// behält dann den lokalen Cache, statt ihn zu leeren. Ein leeres
  /// [WarningFetchResult.zones] bedeutet dagegen: erreichbar, keine Warnungen.
  ///
  /// Quellen, die nur teilweise geladen werden konnten (z. B. ein Warnpolygon
  /// mit unerwartetem Format), stehen in [WarningFetchResult.failedSources];
  /// ihre lesbaren Zonen sind trotzdem enthalten (GUARDRAILS E6).
  Future<WarningFetchResult?> fetchDangerZones() async {
    final zones = <DangerZone>[];
    final reached = <WarningSource>[];
    final failed = <WarningSource>[];
    var responded = 0;

    for (final source in sources) {
      final fromSource = await _fetchSource(source);
      if (fromSource == null) {
        failed.add(source);
        continue;
      }
      responded++;
      zones.addAll(fromSource.zones);
      if (fromSource.complete) {
        reached.add(source);
      } else {
        failed.add(source);
      }
    }

    if (responded == 0) return null;
    return WarningFetchResult(
      zones: zones,
      reachedSources: reached,
      failedSources: failed,
    );
  }

  /// `null` = Feed nicht erreichbar oder Antwort passt nicht zum Schema
  /// (GUARDRAILS E6) — im Unterschied zu „keine Warnungen".
  /// `complete == false` = Liste gelesen, aber mindestens ein Warnpolygon
  /// nicht.
  Future<({List<DangerZone> zones, bool complete})?> _fetchSource(
    WarningSource source,
  ) async {
    final Object? data;
    try {
      final response = await dio.get('$_baseUrl/${source.feed}/mapData.json');
      data = response.data;
    } catch (_) {
      return null;
    }
    // Eine Wartungsseite (HTML) oder ein geändertes Format darf nie als
    // „keine Warnungen" durchgehen.
    if (data is! List) return null;

    final warnings = <_WarningEntry>[];
    for (final item in data) {
      final entry = _WarningEntry.parse(item);
      if (entry == null) return null;
      warnings.add(entry);
    }

    final perWarning = await _mapPooled(
      warnings,
      (w) => _fetchPolygons(source, w.id, w.label, w.severity),
    );
    final zones = <DangerZone>[];
    var complete = true;
    for (final result in perWarning) {
      if (result == null) {
        complete = false;
      } else {
        zones.addAll(result);
      }
    }
    return (zones: zones, complete: complete);
  }

  /// `null` = Polygon nicht ladbar oder Format unerwartet.
  Future<List<DangerZone>?> _fetchPolygons(
    WarningSource source,
    String warnId,
    String label,
    WarningSeverity severity,
  ) async {
    try {
      final response = await dio.get('$_baseUrl/warnings/$warnId.geojson');
      final data = response.data;
      if (data is! Map) return null;
      final features = data['features'];
      if (features is! List) return null;
      final zones = <DangerZone>[];
      var area = 0;
      for (final feature in features) {
        final geometry = (feature as Map)['geometry'] as Map? ?? {};
        for (final ring in _outerRings(geometry)) {
          if (ring.length < 3) continue;
          zones.add(DangerZone(
            // Eindeutig pro Quelle und Teilfläche — sonst überschreiben sich
            // mehrere Gebiete derselben Warnung in der DB.
            id: '${source.feed}:$warnId#$area',
            source: source.label,
            polygon: ring,
            label: label,
            severity: severity,
            fetchedAt: DateTime.now(),
          ));
          area++;
        }
      }
      return zones;
    } catch (_) {
      return null;
    }
  }

  // Polygon → äußerer Ring; MultiPolygon → äußerer Ring je Teilpolygon.
  List<List<List<double>>> _outerRings(Map geometry) {
    final coords = geometry['coordinates'] as List? ?? [];
    switch (geometry['type']) {
      case 'Polygon':
        return coords.isEmpty ? const [] : [_ring(coords.first as List)];
      case 'MultiPolygon':
        return [
          for (final poly in coords)
            if ((poly as List).isNotEmpty) _ring(poly.first as List)
        ];
      default:
        return const [];
    }
  }

  // GeoJSON-Positionen → [lon, lat]
  List<List<double>> _ring(List raw) => raw
      .whereType<List>()
      .where((p) => p.length >= 2)
      .map((p) => [(p[0] as num).toDouble(), (p[1] as num).toDouble()])
      .toList();

  /// Wie `Future.wait(items.map(task))`, aber mit höchstens
  /// [_maxParallelRequests] gleichzeitig offenen Requests.
  Future<List<T>> _mapPooled<S, T>(
    List<S> items,
    Future<T> Function(S) task,
  ) async {
    final results = List<T?>.filled(items.length, null);
    var next = 0;

    Future<void> worker() async {
      while (true) {
        final index = next++;
        if (index >= items.length) return;
        results[index] = await task(items[index]);
      }
    }

    final workers = min(_maxParallelRequests, items.length);
    await Future.wait(List.generate(workers, (_) => worker()));
    return results.cast<T>();
  }
}

/// Ein Eintrag aus `mapData.json`, nach Schema geprüft (GUARDRAILS E6).
class _WarningEntry {
  final String id;
  final String label;
  final WarningSeverity severity;

  const _WarningEntry(this.id, this.label, this.severity);

  /// `null`, wenn der Eintrag nicht zum erwarteten Schema passt.
  static _WarningEntry? parse(Object? item) {
    if (item is! Map) return null;
    final id = item['id'];
    if (id is! String || id.isEmpty) return null;

    final titles = item['i18nTitle'];
    final titleMap = titles is Map ? titles : const <Object?, Object?>{};
    final german = titleMap['de'];
    final label = german is String
        ? german
        : titleMap.values.whereType<String>().firstOrNull ?? 'Warnung';

    final rawSeverity = item['severity'];
    final severity =
        WarningSeverity.parse(rawSeverity is String ? rawSeverity : null);
    return _WarningEntry(id, label, severity);
  }
}
