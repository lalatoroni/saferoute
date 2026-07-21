import 'package:dio/dio.dart';
import '../models/danger_zone.dart';

/// Lädt Bevölkerungsschutz-Warnungen (MoWaS — das, was NINA anzeigt) von der
/// offiziellen API des BBK. Zwei Schritte:
///   1. GET /mowas/mapData.json        → aktive Warnungen (id, i18nTitle, …)
///   2. GET /warnings/{id}.geojson     → Polygone je Warnung (FeatureCollection)
class NinaService {
  static const _baseUrl = 'https://warnung.bund.de/api31';

  final Dio dio;
  NinaService({Dio? dio}) : dio = dio ?? Dio();

  /// Gibt `null` zurück, wenn die Warnliste nicht erreichbar ist —
  /// der Aufrufer behält dann den lokalen Cache statt ihn zu leeren.
  /// Eine leere Liste bedeutet: erreichbar, aber keine aktiven Warnungen.
  Future<List<DangerZone>?> fetchDangerZones() async {
    final List warnings;
    try {
      final response = await dio.get('$_baseUrl/mowas/mapData.json');
      warnings = response.data as List;
    } catch (_) {
      return null;
    }

    final results = await Future.wait(warnings.map((item) async {
      final id = item['id'] as String?;
      if (id == null) return const <DangerZone>[];
      final titles = item['i18nTitle'] as Map? ?? {};
      final label = (titles['de'] as String?) ??
          (titles.values.isEmpty ? 'Warnung' : titles.values.first as String);
      return _fetchPolygons(id, label);
    }));
    return results.expand((zones) => zones).toList();
  }

  Future<List<DangerZone>> _fetchPolygons(String warnId, String label) async {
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
            // Eindeutig pro Teilfläche — sonst überschreiben sich
            // mehrere Gebiete derselben Warnung in der DB.
            id: '$warnId#$area',
            source: 'NINA',
            polygon: ring,
            label: label,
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
}
