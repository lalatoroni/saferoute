import '../data/country_areas.dart';

/// Bestimmt offline, ob ein Punkt in Deutschland, Österreich oder der
/// Schweiz liegt. Grundlage für die Perspektive der Grenzübergänge: Wer in
/// Österreich ist, braucht Übergänge aus Österreich hinaus, nicht nach
/// Österreich hinein.
///
/// Genauigkeit an der Grenze etwa 150 m (vereinfachte Landesflächen).
class CountryLocator {
  const CountryLocator();

  /// `DE`, `AT`, `CH` oder `null` außerhalb dieser drei Länder.
  String? countryAt({required double lon, required double lat}) {
    for (final entry in countryOuterRings.entries) {
      final inOuter = entry.value.any((ring) => _contains(ring, lon, lat));
      if (!inOuter) continue;
      final holes = countryHoles[entry.key] ?? const <List<double>>[];
      if (holes.any((ring) => _contains(ring, lon, lat))) continue;
      return entry.key;
    }
    return null;
  }

  /// Ray-Casting auf einem flachen Ring [lon, lat, lon, lat, …].
  static bool _contains(List<double> ring, double x, double y) {
    var inside = false;
    final n = ring.length ~/ 2;
    var j = n - 1;
    for (var i = 0; i < n; i++) {
      final xi = ring[2 * i], yi = ring[2 * i + 1];
      final xj = ring[2 * j], yj = ring[2 * j + 1];
      if ((yi > y) != (yj > y) &&
          x < (xj - xi) * (y - yi) / (yj - yi) + xi) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }
}
