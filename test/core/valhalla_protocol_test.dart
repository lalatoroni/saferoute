import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/services/valhalla_protocol.dart';

/// Anfrage und Antwort für Valhalla auf dem Gerät.
void main() {
  Map<String, dynamic> trip({String shape = ''}) => {
        'trip': {
          'summary': {'length': 247.3, 'time': 12000},
          'legs': [
            {'shape': shape}
          ]
        }
      };

  test('liest Länge und Dauer aus der Valhalla-Antwort', () {
    final result = ValhallaProtocol.parseResponse(trip());
    expect(result, isNotNull);
    expect(result!.distanceKm, closeTo(247.3, 0.1));
    expect(result.durationMinutes, 200); // 12000 s / 60
  });

  test('Fehlerantwort oder fremdes Format ergibt null', () {
    expect(ValhallaProtocol.parseResponse({'code': 442, 'message': 'No path'}),
        isNull);
    expect(ValhallaProtocol.parseResponse('kaputt'), isNull);
    expect(ValhallaProtocol.parseResponse(null), isNull);
  });

  test('dekodiert die Polyline mit Präzision 6 als [lon, lat]', () {
    // Valhalla-Beispiel: (lat 38.5, lon -120.2), (40.7, -120.95)
    final result = ValhallaProtocol.parseResponse(
        trip(shape: '_izlhA~rlgdF_{geC~ywl@'));
    expect(result!.waypoints.first[0], closeTo(-120.2, 1e-6));
    expect(result.waypoints.first[1], closeTo(38.5, 1e-6));
    expect(result.waypoints[1][0], closeTo(-120.95, 1e-6));
  });

  test('übergibt Gefahrenzonen als geschlossene exclude_polygons', () {
    final body = ValhallaProtocol.buildRequest(
      fromLon: 11.58,
      fromLat: 48.13,
      toLon: 12.85,
      toLat: 47.67,
      excludePolygons: [
        [
          [8.0, 48.0],
          [8.1, 48.0],
          [8.1, 48.1],
        ]
      ],
    );
    expect(body['exclude_polygons'], [
      [
        [8.0, 48.0],
        [8.1, 48.0],
        [8.1, 48.1],
        [8.0, 48.0], // Ring wurde geschlossen
      ]
    ]);
    expect(body['locations'], [
      {'lon': 11.58, 'lat': 48.13},
      {'lon': 12.85, 'lat': 47.67},
    ]);
  });

  test('ohne Zonen kein exclude_polygons, degenerierte Ringe werden gefiltert',
      () {
    final body = ValhallaProtocol.buildRequest(
      fromLon: 11.58,
      fromLat: 48.13,
      toLon: 12.85,
      toLat: 47.67,
      excludePolygons: [
        [
          [8.0, 48.0],
          [8.1, 48.0],
        ] // nur 2 Punkte → kein gültiges Polygon
      ],
    );
    expect(body.containsKey('exclude_polygons'), isFalse);
  });
}
