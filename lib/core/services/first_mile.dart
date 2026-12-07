import '../data/geo.dart' as geo;

/// Stück zwischen eigener Position und Einstieg ins Straßennetz des Pakets
/// (Issue #17, GUARDRAILS A10, A11).
///
/// Das Hauptstraßen-Paket kennt keine Wohnstraßen. Valhalla beginnt die
/// Route deshalb am nächsten Hauptstraßenpunkt. Den Weg dorthin kennt die
/// App nicht: Sie zeigt nur die Richtung, als Luftlinie.
class FirstMile {
  /// Ab dieser Länge wird die Luftlinie gezeigt. Darunter ist es GPS-Rauschen
  /// oder die Straße vor der Tür.
  static const minShownKm = 0.05;

  /// Hinweis an der Luftlinie (A10).
  static const hint = 'Kein Weg – nur Richtung zur nächsten Hauptstraße';

  final List<double> from;
  final List<double> entry;
  final double distanceKm;

  /// Die Luftlinie berührt eine sperrende Gefahrenzone (A11).
  final bool crossesZone;

  /// Der Einstiegspunkt selbst liegt in einer sperrenden Gefahrenzone (A11).
  final bool entryInZone;

  const FirstMile({
    required this.from,
    required this.entry,
    required this.distanceKm,
    required this.crossesZone,
    required this.entryInZone,
  });

  /// Erste Meile von [from] zum ersten Punkt der Route [waypoints].
  /// [zones]: sperrende Gefahrenzonen als Ringe aus `[lon, lat]`.
  static FirstMile? of(
    List<double> from,
    List<List<double>> waypoints,
    List<List<List<double>>> zones,
  ) {
    if (waypoints.isEmpty) return null;
    final entry = waypoints.first;
    return FirstMile(
      from: from,
      entry: entry,
      distanceKm: geo.distanceKm(from, entry),
      crossesZone: zones.any((z) => geo.segmentTouchesRing(from, entry, z)),
      entryInZone: zones.any((z) => geo.pointInRing(entry, z)),
    );
  }

  bool get isShown => distanceKm >= minShownKm;

  /// Eine Luftlinie unter [minShownKm] wird nicht gezeigt und kann auch
  /// nicht durch eine Zone „führen“.
  bool get isWarning => entryInZone || (crossesZone && isShown);

  String? get warningText {
    if (entryInZone) {
      return 'Achtung: Die nächste Hauptstraße liegt in einer Gefahrenzone.';
    }
    if (crossesZone && isShown) {
      return 'Achtung: Die Richtung zur Hauptstraße führt durch eine '
          'Gefahrenzone. Weg selbst wählen.';
    }
    return null;
  }
}
