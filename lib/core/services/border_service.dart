import 'dart:math';

import '../data/dach_borders.dart';
import 'country_locator.dart';

class BorderCrossing {
  /// Land, aus dem man über diesen Übergang ausreist.
  final String from;

  /// Zielland hinter dem Übergang.
  final String country;
  final double lon;
  final double lat;
  final String name;
  final double distanceKm;

  const BorderCrossing({
    this.from = 'DE',
    required this.country,
    required this.lon,
    required this.lat,
    required this.name,
    required this.distanceKm,
  });
}

class BorderService {
  final CountryLocator locator;

  const BorderService({this.locator = const CountryLocator()});

  /// Übergänge aus dem Land, in dem [lon]/[lat] liegt, nach Luftlinie
  /// sortiert, nächster zuerst.
  ///
  /// Grundlage für die Zielauswahl (GUARDRAILS A9): Der nächste Übergang ist
  /// nur ein Vorschlag — er kann geschlossen oder überlastet sein.
  ///
  /// [fromCountry] überschreibt die automatische Landesbestimmung. Liegt der
  /// Punkt in keinem der drei Länder (z. B. auf dem Bodensee), gilt das Land
  /// des nächstgelegenen Übergangs.
  List<BorderCrossing> rankedCrossings({
    required double lon,
    required double lat,
    String? fromCountry,
  }) {
    final all = [
      for (final p in borderPoints)
        BorderCrossing(
          from: p.from,
          country: p.to,
          lon: p.lon,
          lat: p.lat,
          name: p.name,
          distanceKm: _haversineKm(lat, lon, p.lat, p.lon),
        ),
    ]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));

    final from = fromCountry ??
        locator.countryAt(lon: lon, lat: lat) ??
        all.first.from;
    final own = all.where((c) => c.from == from).toList();
    return own.isEmpty ? all : own;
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
