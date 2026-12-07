import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/data/geo.dart';
import 'package:saferoute/core/models/route_result.dart';
import 'package:saferoute/core/services/first_mile.dart';
import 'package:saferoute/core/services/route_engine.dart';
import 'package:saferoute/core/services/route_planner.dart';

/// Hauptstraßennetz als Liste von Punkten: Die Route beginnt am nächsten
/// Punkt, der nicht in einer Sperrzone liegt — oder, wenn [snapsIntoZones],
/// auch in einer (wie ein Valhalla, das Zonen beim Einrasten nicht kennt).
class _MainRoads implements RouteEngine {
  final List<List<double>> roadPoints;
  final bool snapsIntoZones;
  final starts = <List<double>>[];

  _MainRoads(this.roadPoints, {this.snapsIntoZones = false});

  @override
  String get label => 'Offline-Routing Hauptstraßen';

  @override
  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    final from = [fromLon, fromLat];
    starts.add(from);
    final candidates = roadPoints
        .where((p) =>
            snapsIntoZones || !excludePolygons.any((z) => pointInRing(p, z)))
        .toList()
      ..sort((a, b) => distanceKm(from, a).compareTo(distanceKm(from, b)));
    if (candidates.isEmpty) return null;
    return RouteResult(
      waypoints: [
        candidates.first,
        [toLon, toLat],
      ],
      distanceKm: 50,
      durationMinutes: 40,
      destinationCountry: '',
      calculatedAt: DateTime(2026, 12, 7),
    );
  }
}

List<List<double>> _square(double lon, double lat, double d) => [
      [lon - d, lat - d],
      [lon + d, lat - d],
      [lon + d, lat + d],
      [lon - d, lat + d],
    ];

void main() {
  group('Geometrie', () {
    final square = _square(8.0, 48.0, 0.01);

    test('Punkt im Ring', () {
      expect(pointInRing([8.0, 48.0], square), isTrue);
      expect(pointInRing([8.05, 48.0], square), isFalse);
    });

    test('Strecke durch den Ring, ohne Endpunkt darin', () {
      expect(segmentTouchesRing([7.98, 48.0], [8.02, 48.0], square), isTrue);
      expect(segmentTouchesRing([7.98, 48.02], [8.02, 48.02], square), isFalse);
    });

    test('Entfernung und Versatz passen zusammen', () {
      final p = offsetKm([8.0, 48.0], 2, 90);
      expect(distanceKm([8.0, 48.0], p), closeTo(2, 0.01));
      expect(p[1], closeTo(48.0, 1e-6));
      expect(p[0], greaterThan(8.0));
    });
  });

  group('GUARDRAILS A10 – Luftlinie ist kein Weg', () {
    test('kurze Lücke wird nicht als Luftlinie gezeigt', () {
      final fm = FirstMile.of([8.0, 48.0], [
        [8.0003, 48.0],
        [9.0, 48.0],
      ], const [])!;
      expect(fm.isShown, isFalse);
    });

    test('Luftlinie zur Hauptstraße mit Länge, ohne Warnung', () {
      final fm = FirstMile.of([8.0, 48.0], [
        [8.0, 48.02],
        [9.0, 48.0],
      ], const [])!;
      expect(fm.isShown, isTrue);
      expect(fm.distanceKm, closeTo(2.2, 0.1));
      expect(fm.isWarning, isFalse);
      expect(fm.entry, [8.0, 48.02]);
    });

    test('Hinweistext nennt, dass es kein Weg ist', () {
      expect(FirstMile.hint, contains('Kein Weg'));
      expect(FirstMile.hint, contains('Richtung'));
    });
  });

  group('GUARDRAILS A11 – Einstieg nicht in einer Gefahrenzone', () {
    final home = [8.0, 48.0];

    test('Luftlinie durch eine Zone: sichtbare Warnung', () async {
      // Zone zwischen Haus und Straße, Straße selbst frei.
      final zone = _square(8.0, 48.01, 0.003);
      final plan = await RoutePlanner([
        _MainRoads([
          [8.0, 48.02],
        ]),
      ]).plan(
        fromLon: home[0],
        fromLat: home[1],
        toLon: 9.0,
        toLat: 48.0,
        excludePolygons: [zone],
      );
      expect(plan.firstMile!.crossesZone, isTrue);
      expect(plan.firstMile!.entryInZone, isFalse);
      expect(plan.isWarning, isTrue);
      expect(plan.statusText, contains('Gefahrenzone'));
    });

    test('Engine rastet in der Zone ein: Ersatzstart außerhalb wird gewählt',
        () async {
      final zone = _square(8.0, 48.01, 0.004);
      final roads = _MainRoads([
        [8.0, 48.01], // nächster Punkt, aber in der Zone
        [8.03, 48.0], // weiter weg, frei
        [7.9, 48.0], // noch weiter, frei
      ], snapsIntoZones: true);
      final plan = await RoutePlanner([roads]).plan(
        fromLon: home[0],
        fromLat: home[1],
        toLon: 9.0,
        toLat: 48.0,
        excludePolygons: [zone],
      );
      expect(plan.firstMile!.entryInZone, isFalse);
      expect(plan.route!.waypoints.first, [8.03, 48.0],
          reason: 'nächster freier Einstieg');
      // Luftlinie beginnt an der echten Position, nicht am Ersatzstart.
      expect(plan.firstMile!.from, home);
      expect(roads.starts.length, greaterThan(1));
    });

    test('kein freier Einstieg auffindbar: Warnung statt Stille', () async {
      final zone = _square(8.0, 48.0, 0.2); // alles in der Zone
      final plan = await RoutePlanner([
        _MainRoads([
          [8.0, 48.01],
        ], snapsIntoZones: true),
      ]).plan(
        fromLon: home[0],
        fromLat: home[1],
        toLon: 9.0,
        toLat: 48.0,
        excludePolygons: [zone],
      );
      expect(plan.hasRoute, isTrue);
      expect(plan.firstMile!.entryInZone, isTrue);
      expect(plan.isWarning, isTrue);
      expect(plan.statusText, contains('Hauptstraße liegt in einer Gefahrenzone'));
    });

    test('Ersatzsuche ist reproduzierbar', () async {
      final zone = _square(8.0, 48.01, 0.004);
      Future<List<double>> entry() async {
        final plan = await RoutePlanner([
          _MainRoads([
            [8.0, 48.01],
            [8.03, 48.0],
            [7.97, 48.0],
          ], snapsIntoZones: true),
        ]).plan(
          fromLon: home[0],
          fromLat: home[1],
          toLon: 9.0,
          toLat: 48.0,
          excludePolygons: [zone],
        );
        return plan.route!.waypoints.first;
      }

      expect(await entry(), await entry());
    });

    test('ohne Zonen keine Ersatzsuche', () async {
      final roads = _MainRoads([
        [8.0, 48.01],
      ]);
      await RoutePlanner([roads]).plan(
          fromLon: home[0], fromLat: home[1], toLon: 9.0, toLat: 48.0);
      expect(roads.starts, hasLength(1));
    });
  });
}
