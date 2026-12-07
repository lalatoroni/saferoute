// On-Device-Routing auf echtem Android-Emulator bzw. iOS-Simulator (#17).
//
// Läuft nur im Workflow `.github/workflows/on-device-routing.yml`. Das
// Kachelpaket (Luxemburg, Valhalla 3.9.2) kommt
// - auf Android über HTTP vom Runner (TILES_URL, Emulator-Host 10.0.2.2),
// - auf iOS direkt aus dem Dateisystem des Macs (TILES_PATH).
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:saferoute/core/services/on_device_route_engine.dart';
import 'package:saferoute/core/services/route_planner.dart';

const tilesUrl = String.fromEnvironment('TILES_URL');
const tilesPath = String.fromEnvironment('TILES_PATH');

Future<String> _tiles() async {
  if (tilesPath.isNotEmpty) return tilesPath;
  expect(tilesUrl, isNotEmpty, reason: 'TILES_URL oder TILES_PATH fehlt');
  final dir = await getApplicationSupportDirectory();
  final tar = File('${dir.path}/test-tiles.tar');
  final client = HttpClient();
  final response = await (await client.getUrl(Uri.parse(tilesUrl))).close();
  await response.pipe(tar.openWrite());
  client.close();
  return tar.path;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Valhalla routet auf dem Gerät, mit und ohne Sperrzone', (
    tester,
  ) async {
    final path = await _tiles();
    final engine = OnDeviceRouteEngine(
      label: 'Gerät',
      id: 'test',
      tilesPath: () async => path,
    );
    final watch = Stopwatch()..start();

    // Luxemburg-Stadt -> Grenzübergang Schengen (A13)
    final direct = await engine.route(
      fromLon: 6.1300,
      fromLat: 49.6100,
      toLon: 6.3670,
      toLat: 49.4700,
    );
    // ignore: avoid_print
    print(
      'ONDEVICE route_ms=${watch.elapsedMilliseconds} '
      'km=${direct?.distanceKm} min=${direct?.durationMinutes}',
    );
    expect(direct, isNotNull);
    expect(direct!.distanceKm, greaterThan(15));
    expect(direct.waypoints.length, greaterThan(10));

    // Sperrzone über der A13 bei Frisange: Route muss ausweichen (A3).
    final zone = [
      [6.18, 49.50],
      [6.26, 49.50],
      [6.26, 49.54],
      [6.18, 49.54],
    ];
    final plan = await RoutePlanner([engine]).plan(
      fromLon: 6.1300,
      fromLat: 49.6100,
      toLon: 6.3670,
      toLat: 49.4700,
      excludePolygons: [zone],
    );
    // ignore: avoid_print
    print(
      'ONDEVICE avoid km=${plan.route?.distanceKm} '
      'avoids=${plan.avoidsZones} status="${plan.statusText}"',
    );
    expect(plan.hasRoute, isTrue);
    expect(plan.avoidsZones, isTrue);
    expect(plan.engineLabel, 'Gerät');

    // Echte Warnpolygone haben Hunderte Eckpunkte und viele Kilometer
    // Umfang. Valhallas Vorgaben (100 Eckpunkte, 10 km) lehnen so etwas ab;
    // die Brücken heben das an (MainActivity.kt, SaferouteValhallaPlugin).
    final ring = [
      for (var i = 0; i < 300; i++)
        [
          6.215 + 0.045 * cos(2 * pi * i / 300),
          49.515 + 0.03 * sin(2 * pi * i / 300),
        ],
    ];
    final big = await RoutePlanner([engine]).plan(
      fromLon: 6.1300,
      fromLat: 49.6100,
      toLon: 6.3670,
      toLat: 49.4700,
      excludePolygons: [ring],
    );
    // ignore: avoid_print
    print(
      'ONDEVICE big km=${big.route?.distanceKm} '
      'avoids=${big.avoidsZones} status="${big.statusText}"',
    );
    expect(big.hasRoute, isTrue);
    expect(big.avoidsZones, isTrue);

    // Kein Weg ins Meer: ehrlich null, kein Absturz.
    final none = await engine.route(
      fromLon: 6.13,
      fromLat: 49.61,
      toLon: 3.0,
      toLat: 54.0,
    );
    expect(none, isNull);

    await engine.release();
  });
}
