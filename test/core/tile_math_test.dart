import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/data/tile_math.dart';
import 'package:saferoute/core/data/tile_source.dart';

void main() {
  group('GeoBounds', () {
    test('umschließt alle Punkte', () {
      final bounds = GeoBounds.around([
        [8.0, 48.0],
        [11.5, 47.5],
        [9.0, 49.2],
      ])!;
      expect(bounds.minLon, 8.0);
      expect(bounds.maxLon, 11.5);
      expect(bounds.minLat, 47.5);
      expect(bounds.maxLat, 49.2);
    });

    test('gibt null für eine leere Punktliste', () {
      expect(GeoBounds.around(const []), isNull);
    });

    test('padded erweitert Breite exakt und Länge breitenkorrigiert', () {
      final bounds = GeoBounds.around([
        [11.58, 48.13]
      ])!.padded(11.132); // exakt 0.1° Breite

      expect(bounds.maxLat - 48.13, closeTo(0.1, 1e-6));
      // Auf 48° Nord ist ein Längengrad kürzer — der Puffer also breiter.
      expect(bounds.maxLon - 11.58, greaterThan(0.1));
      expect(bounds.maxLon - 11.58, closeTo(0.1 / 0.6691, 1e-3));
    });

    test('tilesAtZoom deckt die Box lückenlos ab', () {
      const bounds = GeoBounds(
        minLon: 11.0,
        minLat: 48.0,
        maxLon: 12.0,
        maxLat: 48.5,
      );
      final tiles = bounds.tilesAtZoom(10).toList();

      expect(tiles, isNotEmpty);
      // Ecken der Box müssen enthalten sein.
      final southWest = TileId(
        10,
        GeoBounds.lonToTileX(11.0, 10),
        GeoBounds.latToTileY(48.0, 10),
      );
      final northEast = TileId(
        10,
        GeoBounds.lonToTileX(12.0, 10),
        GeoBounds.latToTileY(48.5, 10),
      );
      expect(tiles, contains(southWest));
      expect(tiles, contains(northEast));
      expect(tiles.toSet().length, tiles.length, reason: 'keine Duplikate');
    });

    test('Kachel-Y wächst nach Süden', () {
      expect(
        GeoBounds.latToTileY(54.0, 8),
        lessThan(GeoBounds.latToTileY(48.0, 8)),
      );
    });
  });

  group('corridorTiles', () {
    final munichToSalzburg = [
      [11.58, 48.13],
      [12.10, 48.05],
      [12.70, 47.90],
      [13.04, 47.80],
    ];

    test('deckt Start und Ziel ab', () {
      final tiles = corridorTiles(
        waypoints: munichToSalzburg,
        radiusKm: 8,
        minZoom: 8,
        maxZoom: 10,
      );

      for (final point in [munichToSalzburg.first, munichToSalzburg.last]) {
        final tile = TileId(
          10,
          GeoBounds.lonToTileX(point[0], 10),
          GeoBounds.latToTileY(point[1], 10),
        );
        expect(tiles, contains(tile));
      }
    });

    test('bleibt deutlich kleiner als die volle Bounding-Box', () {
      // Lange Diagonale: Hamburg → Basel. Die Box ist hier ein Vielfaches
      // des tatsächlich befahrenen Korridors.
      final route = [
        [10.0, 53.55],
        [8.68, 50.11],
        [7.59, 47.55],
      ];
      const zoom = 9;

      final corridor = corridorTiles(
        waypoints: route,
        radiusKm: 8,
        minZoom: zoom,
        maxZoom: zoom,
      );
      final boxTiles =
          GeoBounds.around(route)!.padded(8).tilesAtZoom(zoom).length;

      expect(corridor.length, lessThan(boxTiles ~/ 2));
    });

    test('leere Route ergibt keine Kacheln', () {
      expect(
        corridorTiles(
          waypoints: const [],
          radiusKm: 8,
          minZoom: 8,
          maxZoom: 12,
        ),
        isEmpty,
      );
    });

    test('Einzelpunkt ergibt einen Umkreis', () {
      final tiles = corridorTiles(
        waypoints: [
          [11.58, 48.13]
        ],
        radiusKm: 8,
        minZoom: 12,
        maxZoom: 12,
      );
      expect(tiles.length, greaterThan(1));
    });

    test('bricht ab, statt heimlich einen Teil-Download zu starten', () {
      expect(
        () => corridorTiles(
          waypoints: munichToSalzburg,
          radiusKm: 8,
          minZoom: 8,
          maxZoom: 16,
          maxTiles: 500,
        ),
        throwsA(isA<TileBudgetExceeded>()),
      );
    });

    test('mehr Zoomstufen bedeuten mehr Kacheln', () {
      int count(int maxZoom) => corridorTiles(
            waypoints: munichToSalzburg,
            radiusKm: 8,
            minZoom: 8,
            maxZoom: maxZoom,
          ).length;

      expect(count(11), greaterThan(count(10)));
    });
  });

  group('TileSource', () {
    test('sperrt Bulk-Download gegen den öffentlichen OSM-Server', () {
      // Ohne --dart-define=TILE_URL läuft der Test auf dem OSM-Default.
      expect(TileSource.isOsmDefault, isTrue);
      expect(TileSource.allowsBulkDownload, isFalse);
    });

    test('setzt z/x/y in die Vorlage ein', () {
      expect(
        TileSource.tileUrl(
          12,
          2185,
          1421,
          template: 'https://tiles.example/{z}/{x}/{y}.png',
        ),
        'https://tiles.example/12/2185/1421.png',
      );
    });
  });

  test('formatTileBudget nennt Anzahl und geschätzte Größe', () {
    expect(formatTileBudget(1024), contains('1024 Kacheln'));
    expect(formatTileBudget(1024), contains('15 MB'));
  });
}
