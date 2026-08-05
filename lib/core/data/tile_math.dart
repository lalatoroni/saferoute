import 'dart:math';

/// Slippy-Map-Kachel (Web Mercator / EPSG:3857) — dieselbe Adressierung,
/// die auch der Tile-Server verwendet.
class TileId {
  final int z;
  final int x;
  final int y;

  const TileId(this.z, this.x, this.y);

  @override
  bool operator ==(Object other) =>
      other is TileId && other.z == z && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(z, x, y);

  @override
  String toString() => '$z/$x/$y';
}

/// Achsenparalleles Rechteck in WGS84.
class GeoBounds {
  final double minLon;
  final double minLat;
  final double maxLon;
  final double maxLat;

  const GeoBounds({
    required this.minLon,
    required this.minLat,
    required this.maxLon,
    required this.maxLat,
  });

  /// Umschließendes Rechteck einer Punktfolge aus `[lon, lat]`-Paaren.
  static GeoBounds? around(List<List<double>> points) {
    if (points.isEmpty) return null;
    var minLon = points.first[0], maxLon = points.first[0];
    var minLat = points.first[1], maxLat = points.first[1];
    for (final p in points) {
      minLon = min(minLon, p[0]);
      maxLon = max(maxLon, p[0]);
      minLat = min(minLat, p[1]);
      maxLat = max(maxLat, p[1]);
    }
    return GeoBounds(
      minLon: minLon,
      minLat: minLat,
      maxLon: maxLon,
      maxLat: maxLat,
    );
  }

  /// Erweitert das Rechteck um [km] in alle Richtungen.
  GeoBounds padded(double km) {
    const kmPerDegreeLat = 111.32;
    final latPad = km / kmPerDegreeLat;
    // Längengrade laufen zu den Polen zusammen — auf Höhe der Box rechnen.
    final centerLat = (minLat + maxLat) / 2;
    final lonScale = max(cos(centerLat * pi / 180), 0.01);
    final lonPad = km / (kmPerDegreeLat * lonScale);
    return GeoBounds(
      minLon: (minLon - lonPad).clamp(-180.0, 180.0),
      minLat: (minLat - latPad).clamp(-85.0, 85.0),
      maxLon: (maxLon + lonPad).clamp(-180.0, 180.0),
      maxLat: (maxLat + latPad).clamp(-85.0, 85.0),
    );
  }

  /// Alle Kacheln, die dieses Rechteck auf Zoomstufe [z] berührt.
  Iterable<TileId> tilesAtZoom(int z) sync* {
    final xMin = lonToTileX(minLon, z);
    final xMax = lonToTileX(maxLon, z);
    // Kachel-Y läuft von Nord nach Süd — maxLat liefert den kleineren Index.
    final yMin = latToTileY(maxLat, z);
    final yMax = latToTileY(minLat, z);
    for (var x = xMin; x <= xMax; x++) {
      for (var y = yMin; y <= yMax; y++) {
        yield TileId(z, x, y);
      }
    }
  }

  static int lonToTileX(double lon, int z) {
    final n = 1 << z;
    return ((lon + 180) / 360 * n).floor().clamp(0, n - 1);
  }

  static int latToTileY(double lat, int z) {
    final n = 1 << z;
    final rad = lat * pi / 180;
    final y = (1 - log(tan(rad) + 1 / cos(rad)) / pi) / 2 * n;
    return y.floor().clamp(0, n - 1);
  }
}

/// Kacheln entlang eines Routenkorridors.
///
/// Statt die ganze Bounding-Box der Route zu laden (bei einer Diagonale von
/// München nach Basel ist das ein Vielfaches der tatsächlich benötigten
/// Fläche) wird jedes Streckensegment einzeln um [radiusKm] aufgeweitet.
/// Der Puffer ist gewollt: Wer eine Abfahrt verpasst oder umgeleitet wird,
/// steht sonst genau dann vor leeren Kacheln, wenn er sie am meisten braucht.
///
/// [maxTiles] deckelt das Ergebnis; wird der Deckel überschritten, kommt eine
/// [TileBudgetExceeded]-Exception statt eines stillen Teil-Downloads.
Set<TileId> corridorTiles({
  required List<List<double>> waypoints,
  required double radiusKm,
  required int minZoom,
  required int maxZoom,
  int maxTiles = 60000,
}) {
  final tiles = <TileId>{};
  if (waypoints.isEmpty) return tiles;

  // Einzelpunkt: Umkreis statt Segment.
  final segments = waypoints.length == 1
      ? [
          [waypoints.first, waypoints.first]
        ]
      : [
          for (var i = 0; i < waypoints.length - 1; i++)
            ..._subdivide(waypoints[i], waypoints[i + 1], radiusKm)
        ];

  for (final segment in segments) {
    final bounds = GeoBounds.around(segment)!.padded(radiusKm);
    for (var z = minZoom; z <= maxZoom; z++) {
      for (final tile in bounds.tilesAtZoom(z)) {
        tiles.add(tile);
        if (tiles.length > maxTiles) {
          throw TileBudgetExceeded(maxTiles);
        }
      }
    }
  }
  return tiles;
}

/// Zerlegt ein Streckensegment in Stücke von höchstens [maxStepKm] Länge.
///
/// Ohne das würde eine grob gestützte Route (drei Wegpunkte quer durch
/// Deutschland) pro Segment eine riesige Bounding-Box aufspannen — der
/// „Korridor" wäre dann das halbe Land. Dichte Valhalla-Polylinien haben
/// ohnehin kurze Segmente und laufen hier unverändert durch.
List<List<List<double>>> _subdivide(
  List<double> from,
  List<double> to,
  double maxStepKm,
) {
  final steps = (_approxDistanceKm(from, to) / maxStepKm).ceil();
  if (steps <= 1) {
    return [
      [from, to]
    ];
  }
  final points = <List<double>>[
    for (var i = 0; i <= steps; i++)
      [
        from[0] + (to[0] - from[0]) * i / steps,
        from[1] + (to[1] - from[1]) * i / steps,
      ]
  ];
  return [
    for (var i = 0; i < points.length - 1; i++) [points[i], points[i + 1]]
  ];
}

/// Äquirektangulare Näherung — auf Segmentlängen völlig ausreichend und
/// deutlich billiger als Haversine bei tausenden Polylinien-Punkten.
double _approxDistanceKm(List<double> a, List<double> b) {
  const kmPerDegreeLat = 111.32;
  final meanLat = (a[1] + b[1]) / 2 * pi / 180;
  final dx = (b[0] - a[0]) * cos(meanLat) * kmPerDegreeLat;
  final dy = (b[1] - a[1]) * kmPerDegreeLat;
  return sqrt(dx * dx + dy * dy);
}

/// Erfahrungswert für PNG-Rasterkacheln (256 px) — dient nur der Anzeige
/// vor dem Download, nicht der Abrechnung.
const averageTileBytes = 15 * 1024;

String formatTileBudget(int tileCount) {
  final mb = tileCount * averageTileBytes / (1024 * 1024);
  return '$tileCount Kacheln · ca. ${mb.toStringAsFixed(0)} MB';
}

class TileBudgetExceeded implements Exception {
  final int maxTiles;
  const TileBudgetExceeded(this.maxTiles);

  @override
  String toString() =>
      'Kartenausschnitt zu groß (mehr als $maxTiles Kacheln).';
}
