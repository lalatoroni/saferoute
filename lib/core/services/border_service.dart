import 'dart:math';
import '../data/dach_borders.dart';

class BorderCrossing {
  final String country;
  final double lon;
  final double lat;
  final String name;
  final double distanceKm;

  const BorderCrossing({
    required this.country,
    required this.lon,
    required this.lat,
    required this.name,
    required this.distanceKm,
  });
}

class BorderService {
  /// Alle Grenzübergänge nach Luftlinie sortiert, nächster zuerst.
  ///
  /// Grundlage für die Zielauswahl (GUARDRAILS A9): Der nächste Übergang ist
  /// nur ein Vorschlag — er kann geschlossen oder überlastet sein.
  List<BorderCrossing> rankedCrossings({
    required double lon,
    required double lat,
  }) {
    final all = <BorderCrossing>[];
    dachBorderCrossings.forEach((country, crossings) {
      for (final c in crossings) {
        final cLon = c[0] as double;
        final cLat = c[1] as double;
        all.add(BorderCrossing(
          country: country,
          lon: cLon,
          lat: cLat,
          name: c[2] as String,
          distanceKm: _haversineKm(lat, lon, cLat, cLon),
        ));
      }
    });
    all.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return all;
  }

  BorderCrossing nearestCrossing({required double lon, required double lat}) =>
      rankedCrossings(lon: lon, lat: lat).first;

  double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLon = _rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _rad(double deg) => deg * pi / 180;
}
