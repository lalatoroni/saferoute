import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/services/on_device_routing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = OnDeviceRoutingService.defaultChannel;
  const service = OnDeviceRoutingService();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  final calls = <MethodCall>[];
  Object? routeAnswer;

  setUp(() {
    calls.clear();
    routeAnswer = null;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'configure':
          return true;
        case 'route':
          if (routeAnswer is PlatformException) throw routeAnswer!;
          return routeAnswer;
      }
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('configure reicht den Pfad des Kachelpakets durch', () async {
    expect(await service.configure(tileExtractPath: '/x/tiles.tar'), isTrue);
    expect(calls.single.arguments, {'tileExtract': '/x/tiles.tar'});
  });

  test('sendet dieselbe Anfrage wie der Server-Client, inkl. Sperrzonen',
      () async {
    routeAnswer = jsonEncode({
      'trip': {
        'summary': {'length': 12.5, 'time': 900},
        'legs': [
          {'shape': ''}
        ],
      }
    });
    final result = await service.route(
      fromLon: 6.99,
      fromLat: 49.24,
      toLon: 6.94,
      toLat: 49.21,
      excludePolygons: [
        [
          [6.95, 49.22],
          [6.96, 49.22],
          [6.96, 49.23],
        ]
      ],
    );
    expect(result?.distanceKm, 12.5);
    expect(result?.durationMinutes, 15);

    final request = jsonDecode(calls.single.arguments as String) as Map;
    expect(request['costing'], 'auto');
    final ring = (request['exclude_polygons'] as List).single as List;
    expect(ring.first, ring.last, reason: 'Ring muss geschlossen sein');
  });

  test('Fehlerantwort der Engine ergibt null statt Absturz', () async {
    routeAnswer = jsonEncode({'code': 442, 'message': 'No path could be found'});
    expect(
      await service.route(fromLon: 0, fromLat: 0, toLon: 1, toLat: 1),
      isNull,
    );
  });

  test('PlatformException ergibt null', () async {
    routeAnswer = PlatformException(code: 'ROUTE');
    expect(
      await service.route(fromLon: 0, fromLat: 0, toLon: 1, toLat: 1),
      isNull,
    );
  });
}
