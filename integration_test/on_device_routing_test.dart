// SPIKE (Issue #13): Messung des On-Device-Routings im Android-Emulator.
//
// Läuft nur in der Spike-Workflow-Datei. Das Kachelpaket kommt von einem
// lokalen HTTP-Server des CI-Runners (TILES_URL, Emulator-Host 10.0.2.2).
// Ergebnisse stehen als Zeilen mit "SPIKE " im Log.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saferoute/core/services/on_device_routing_service.dart';

const tilesUrl = String.fromEnvironment('TILES_URL');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('On-Device-Routing Saarland', (tester) async {
    expect(tilesUrl, isNotEmpty, reason: '--dart-define=TILES_URL fehlt');
    final dir = await getApplicationSupportDirectory();
    final tar = File('${dir.path}/tiles.tar');
    final watch = Stopwatch()..start();

    final client = HttpClient();
    final response = await (await client.getUrl(Uri.parse(tilesUrl))).close();
    await response.pipe(tar.openWrite());
    client.close();
    // ignore: avoid_print
    print('SPIKE download_ms=${watch.elapsedMilliseconds} '
        'tar_bytes=${await tar.length()}');

    const service = OnDeviceRoutingService();
    // ignore: avoid_print
    print('SPIKE memory_before=${await service.memoryStats()}');
    watch.reset();
    expect(await service.configure(tileExtractPath: tar.path), isTrue);
    // ignore: avoid_print
    print('SPIKE configure_ms=${watch.elapsedMilliseconds}');

    // Saarbrücken Hbf -> Grenzübergang Goldene Bremm (A6/A320)
    for (var i = 0; i < 5; i++) {
      watch.reset();
      final route = await service.route(
        fromLon: 6.9906,
        fromLat: 49.2410,
        toLon: 6.9380,
        toLat: 49.2110,
      );
      // ignore: avoid_print
      print('SPIKE route_ms=${watch.elapsedMilliseconds} run=$i '
          'km=${route?.distanceKm} min=${route?.durationMinutes}');
      expect(route, isNotNull);
    }

    // Längere Strecke quer durchs Land: Homburg -> Perl (A8)
    watch.reset();
    final longRoute = await service.route(
      fromLon: 7.3390,
      fromLat: 49.3270,
      toLon: 6.3710,
      toLat: 49.4730,
    );
    // ignore: avoid_print
    print('SPIKE long_route_ms=${watch.elapsedMilliseconds} '
        'km=${longRoute?.distanceKm}');
    expect(longRoute, isNotNull);

    // Mit Sperrzone um die Saarbrücker Innenstadt (exclude_polygons)
    watch.reset();
    final avoiding = await service.route(
      fromLon: 6.9906,
      fromLat: 49.2410,
      toLon: 6.9380,
      toLat: 49.2110,
      excludePolygons: [
        [
          [6.975, 49.225],
          [7.005, 49.225],
          [7.005, 49.240],
          [6.975, 49.240],
        ]
      ],
    );
    // ignore: avoid_print
    print('SPIKE exclude_route_ms=${watch.elapsedMilliseconds} '
        'km=${avoiding?.distanceKm}');

    // ignore: avoid_print
    print('SPIKE memory_after=${await service.memoryStats()}');
  });
}
