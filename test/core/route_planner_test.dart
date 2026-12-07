import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/models/route_result.dart';
import 'package:saferoute/core/services/route_engine.dart';
import 'package:saferoute/core/services/route_planner.dart';

/// Engine mit festem Verhalten: liefert eine Route nur, wenn sie erreichbar
/// ist und (bei Sperrzonen) [canAvoid] gilt.
class _FakeEngine implements RouteEngine {
  @override
  final String label;
  final bool reachable;
  final bool canAvoid;
  final bool throws;
  final calls = <int>[]; // Anzahl Sperrzonen je Aufruf

  _FakeEngine(
    this.label, {
    this.reachable = true,
    this.canAvoid = true,
    this.throws = false,
  });

  @override
  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    calls.add(excludePolygons.length);
    if (throws) throw StateError('kaputt');
    if (!reachable) return null;
    if (excludePolygons.isNotEmpty && !canAvoid) return null;
    return RouteResult(
      waypoints: [
        [fromLon, fromLat],
        [toLon, toLat],
      ],
      distanceKm: 10,
      durationMinutes: 12,
      destinationCountry: '',
      calculatedAt: DateTime(2026, 12, 6),
    );
  }
}

// Zwischen Start und Ziel, aber nicht am Startpunkt: Ein Start in der Zone
// ist ein eigener Fall (A11, Gruppe unten).
final _zone = [
  [7.8, 47.8],
  [7.9, 47.8],
  [7.9, 47.9],
];

Future<RoutePlan> _plan(List<RouteEngine> engines,
        {List<List<List<double>>> zones = const []}) =>
    RoutePlanner(engines).plan(
      fromLon: 8.0,
      fromLat: 48.0,
      toLon: 7.6,
      toLat: 47.6,
      excludePolygons: zones,
    );

void main() {
  group('RoutePlanner – Reihenfolge der Engines', () {
    test('nimmt die erste Engine, die eine Route liefert', () async {
      final a = _FakeEngine('Basispaket');
      final b = _FakeEngine('Routing-Server');
      final plan = await _plan([a, b]);
      expect(plan.engineLabel, 'Basispaket');
      expect(plan.failedEngines, isEmpty);
      expect(b.calls, isEmpty);
    });

    test('fällt auf die nächste Engine zurück und nennt die ausgefallene',
        () async {
      final plan = await _plan([
        _FakeEngine('Basispaket', reachable: false),
        _FakeEngine('Routing-Server'),
      ]);
      expect(plan.engineLabel, 'Routing-Server');
      expect(plan.failedEngines, ['Basispaket']);
      expect(plan.isWarning, isFalse);
    });

    test('eine werfende Engine zählt als ausgefallen, nicht als Absturz',
        () async {
      final plan = await _plan([
        _FakeEngine('Basispaket', throws: true),
        _FakeEngine('Routing-Server'),
      ]);
      expect(plan.engineLabel, 'Routing-Server');
      expect(plan.failedEngines, ['Basispaket']);
    });

    test('ohne Engines gibt es ehrlich keine Route', () async {
      final plan = await _plan(const []);
      expect(plan.hasRoute, isFalse);
      expect(plan.isWarning, isTrue);
    });
  });

  group('GUARDRAILS A3 – nie still ohne Sperren routen', () {
    test('umfahrene Zonen: keine Warnung, Anzahl im Text', () async {
      final plan = await _plan([_FakeEngine('Server')], zones: [_zone, _zone]);
      expect(plan.avoidsZones, isTrue);
      expect(plan.isWarning, isFalse);
      expect(plan.statusText, 'Route umfährt 2 Gefahrenzonen.');
    });

    test('Singular bei einer Zone', () async {
      final plan = await _plan([_FakeEngine('Server')], zones: [_zone]);
      expect(plan.statusText, 'Route umfährt 1 Gefahrenzone.');
    });

    test('Umfahrung scheitert: Route ohne Sperren, aber als Warnung',
        () async {
      final engine = _FakeEngine('Server', canAvoid: false);
      final plan = await _plan([engine], zones: [_zone]);
      expect(plan.hasRoute, isTrue);
      expect(plan.avoidsZones, isFalse);
      expect(plan.isWarning, isTrue);
      expect(plan.statusText, contains('nicht umfahren'));
      expect(engine.calls, [1, 0]); // erst mit, dann ohne Sperren
    });

    test('Umfahrung über eine spätere Engine schlägt Route ohne Umfahrung',
        () async {
      final first = _FakeEngine('Basispaket', canAvoid: false);
      final second = _FakeEngine('Routing-Server');
      final plan = await _plan([first, second], zones: [_zone]);
      expect(plan.engineLabel, 'Routing-Server');
      expect(plan.avoidsZones, isTrue);
      expect(first.calls, [1]); // nie ohne Sperren gefragt
    });

    test('ohne sperrende Zonen wird nicht doppelt gefragt', () async {
      final engine = _FakeEngine('Server', reachable: false);
      final plan = await _plan([engine]);
      expect(plan.hasRoute, isFalse);
      expect(engine.calls, [0]);
    });

    test('ohne Zonen: Hinweis „nur Behördendaten“, keine Warnung', () async {
      final plan = await _plan([_FakeEngine('Server')]);
      expect(plan.statusText, contains('Keine sperrenden Gefahrenzonen'));
      expect(plan.isWarning, isFalse);
    });

    test('Ringe mit weniger als 3 Punkten zählen nicht als Zone', () async {
      final plan = await _plan([_FakeEngine('Server')], zones: [
        [
          [8.0, 48.0],
          [8.1, 48.1],
        ]
      ]);
      expect(plan.blockingZones, 0);
    });
  });
}
