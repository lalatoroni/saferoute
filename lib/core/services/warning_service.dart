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

  /// Gibt `null` zurück, wenn **keine** Quelle erreichbar war — der Aufrufer
  /// behält dann den lokalen Cache, statt ihn zu leeren. Ein leeres
  /// [WarningFetchResult.zones] bedeutet dagegen: erreichbar, keine Warnungen.
  Future<WarningFetchResult?> fetchDangerZones() async {
    final zones = <DangerZone>[];
    final reached = <WarningSource>[];
    final failed = <WarningSource>[];

    for (final source in sources) {
      final fromSource = await _fetchSource(source);
      if (fromSource == null) {
        failed.add(source);
      } else {
        reached.add(source);
        zones.addAll(fromSource);
      }
    }

    if (reached.isEmpty) return null;
    return WarningFetchResult(
      zones: zones,
      reachedSources: reached,
      failedSources: failed,
    );
  }

  /// `null` = Feed nicht erreichbar (im Unterschied zu „keine Warnungen").
  Future<List<DangerZone>?> _fetchSource(WarningSource source) async {
    final List warnings;
    try {
      final response = await dio.get('$_baseUrl/${source.feed}/mapData.json');
      warnings = response.data as List;
    } catch (_) {
      return null;
    }

    final perWarning = await _mapPooled(warnings, (item) async {
      final id = (item as Map)['id'] as String?;
      if (id == null) return const <DangerZone>[];
      final titles = item['i18nTitle'] as Map? ?? {};
      final label = (titles['de'] as String?) ??
          (titles.values.isEmpty ? 'Warnung' : titles.values.first as String);
      final severity = WarningSeverity.parse(item['severity'] as String?);
      return _fetchPolygons(source, id, label, severity);
    });
    return perWarning.expand((zones) => zones).toList();
  }

  Future<List<DangerZone>> _fetchPolygons(
    WarningSource source,
    String warnId,
    String label,
    WarningSeverity severity,
  ) async {
    try {
      final response = await dio.get('$_baseUrl/warnings/$warnId.geojson');
      final features = (response.data as Map)['features'] as List? ?? [];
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
      return const [];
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
