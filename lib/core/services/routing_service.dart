import 'package:dio/dio.dart';
import '../models/route_result.dart';
import '../network/network_policy.dart';
import 'route_engine.dart';

/// Routing über einen erreichbaren Valhalla-Server (Phase 1).
///
/// Ab #17 nur noch eine von mehreren [RouteEngine]s; der [RoutePlanner]
/// entscheidet, welche zum Zug kommt.
class RoutingService implements RouteEngine {
  static const baseUrl = String.fromEnvironment(
    'VALHALLA_BASE_URL',
    defaultValue: 'http://localhost:8002',
  );

  final Dio dio;
  RoutingService({Dio? dio}) : dio = dio ?? createSafeDio();

  @override
  String get label => 'Routing-Server';

  /// [excludePolygons]: Gefahrenzonen als Ringe aus [lon, lat]-Paaren —
  /// Valhalla meidet die betroffenen Straßensegmente vollständig.
  @override
  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    try {
      final response = await dio.post(
        '$baseUrl/route',
        data: buildRequest(
          fromLon: fromLon,
          fromLat: fromLat,
          toLon: toLon,
          toLat: toLat,
          costing: costing,
          excludePolygons: excludePolygons,
        ),
      );
      return parseResponse(response.data);
    } catch (_) {
      return null;
    }
  }

  /// Valhalla-`route`-Anfrage. Gemeinsam für Server- und On-Device-Routing,
  /// damit beide exakt dieselben Regeln (Sperrzonen, Einheiten) anwenden.
  static Map<String, dynamic> buildRequest({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) {
    final rings = excludePolygons
        .where((ring) => ring.length >= 3)
        .map(_closedRing)
        .toList();
    return {
      'locations': [
        {'lon': fromLon, 'lat': fromLat},
        {'lon': toLon, 'lat': toLat},
      ],
      'costing': costing,
      if (rings.isNotEmpty) 'exclude_polygons': rings,
      'directions_options': {'units': 'kilometers'},
    };
  }

  /// Valhalla-Antwort → [RouteResult]; `null` bei Fehlerantwort oder
  /// unerwartetem Format.
  static RouteResult? parseResponse(Object? data) {
    try {
      final trip = (data as Map)['trip'] as Map;
      final summary = trip['summary'] as Map;
      final distanceKm = (summary['length'] as num).toDouble();
      final durationSec = (summary['time'] as num).toInt();
      final legs = trip['legs'] as List;
      final shape = legs.isNotEmpty ? legs.first['shape'] as String : '';

      return RouteResult(
        waypoints: _decodePolyline(shape),
        distanceKm: distanceKm,
        durationMinutes: (durationSec / 60).round(),
        destinationCountry: '', // wird vom Aufrufer gesetzt
        calculatedAt: DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  // Valhalla erwartet geschlossene Ringe (erster Punkt = letzter Punkt).
  static List<List<double>> _closedRing(List<List<double>> ring) {
    final first = ring.first;
    final last = ring.last;
    if (first[0] == last[0] && first[1] == last[1]) return ring;
    return [...ring, first];
  }

  // Encoded polyline → [[lon, lat], ...]
  // Valhalla kodiert mit Präzision 6 (1e6), nicht 1e5 wie Google.
  static List<List<double>> _decodePolyline(String encoded) {
    final result = <List<double>>[];
    int index = 0, lat = 0, lng = 0;
    while (index < encoded.length) {
      int b, shift = 0, result2 = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result2 |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += (result2 & 1) != 0 ? ~(result2 >> 1) : result2 >> 1;
      shift = 0;
      result2 = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result2 |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += (result2 & 1) != 0 ? ~(result2 >> 1) : result2 >> 1;
      result.add([lng / 1e6, lat / 1e6]);
    }
    return result;
  }
}
