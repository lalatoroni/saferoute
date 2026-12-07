import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/services/on_device_route_engine.dart';
import 'package:saferoute/core/services/route_planner.dart';

/// Antwort von Valhalla mit kurzer Polyline (Präzision 6).
final _ok = jsonEncode({
  'trip': {
    'summary': {'length': 12.5, 'time': 900},
    'legs': [
      {'shape': '_p~iF~ps|U_ulLnnqC'},
    ],
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('saferoute/valhalla');
  late List<MethodCall> calls;
  late Object? Function(MethodCall) reply;

  setUp(() {
    calls = [];
    reply = (call) => call.method == 'configure' ? true : _ok;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final r = reply(call);
      if (r is PlatformException) throw r;
      return r;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  OnDeviceRouteEngine engine({String? path = '/data/basis/tiles.tar'}) =>
      OnDeviceRouteEngine(
        label: 'Offline-Routing Hauptstraßen',
        id: 'basis-dach',
        tilesPath: () async => path,
      );

  Future<dynamic> route(OnDeviceRouteEngine e,
          {List<List<List<double>>> zones = const []}) =>
      e.route(
        fromLon: 7.0,
        fromLat: 49.2,
        toLon: 6.9,
        toLat: 49.1,
        excludePolygons: zones,
      );

  test('ohne installiertes Paket: keine Route, kein nativer Aufruf', () async {
    expect(await route(engine(path: null)), isNull);
    expect(calls, isEmpty);
  });

  test('öffnet das Paket einmal und routet danach direkt', () async {
    final e = engine();
    final first = await route(e);
    await route(e);

    expect(first, isNotNull);
    expect(first.distanceKm, 12.5);
    expect(first.durationMinutes, 15);
    expect(calls.map((c) => c.method), ['configure', 'route', 'route']);
    expect(calls.first.arguments,
        {'id': 'basis-dach', 'tileExtract': '/data/basis/tiles.tar'});
  });

  test('gibt Gefahrenzonen als exclude_polygons an Valhalla (A3)', () async {
    await route(engine(), zones: [
      [
        [6.95, 49.15],
        [6.97, 49.15],
        [6.97, 49.17],
      ],
    ]);
    final request = jsonDecode(calls.last.arguments['request'] as String) as Map;
    final rings = request['exclude_polygons'] as List;
    expect(rings, hasLength(1));
    // Geschlossener Ring.
    expect((rings.first as List).first, (rings.first as List).last);
  });

  test('kein Weg gefunden: null, Paket bleibt offen', () async {
    final e = engine();
    reply = (call) => call.method == 'configure'
        ? true
        : PlatformException(code: 'ROUTE', message: 'No path');
    expect(await route(e), isNull);
    reply = (call) => call.method == 'configure' ? true : _ok;
    expect(await route(e), isNotNull);
    expect(calls.where((c) => c.method == 'configure'), hasLength(1));
  });

  test('defekte Instanz: wird beim nächsten Mal neu geöffnet', () async {
    final e = engine();
    reply = (call) => call.method == 'configure'
        ? true
        : PlatformException(code: 'STATE');
    expect(await route(e), isNull);
    reply = (call) => call.method == 'configure' ? true : _ok;
    expect(await route(e), isNotNull);
    expect(calls.where((c) => c.method == 'configure'), hasLength(2));
  });

  test('Paket lässt sich nicht öffnen: null, kein Absturz', () async {
    reply = (call) => PlatformException(code: 'CONFIG');
    expect(await route(engine()), isNull);
  });

  test('ohne native Seite (z. B. iOS heute): null', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    expect(await route(engine()), isNull);
  });

  test('RoutePlanner nutzt das Gerät vor dem Server', () async {
    final plan = await RoutePlanner([engine()]).plan(
      fromLon: 7.0,
      fromLat: 49.2,
      toLon: 6.9,
      toLat: 49.1,
    );
    expect(plan.engineLabel, 'Offline-Routing Hauptstraßen');
    expect(plan.avoidsZones, isTrue);
  });
}
