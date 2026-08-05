/// Amtliche Warnquellen, die der BBK-Aggregator `warnung.bund.de/api31`
/// bündelt. Alle Feeds liefern dasselbe Schema:
///   GET /{feed}/mapData.json     → aktive Warnungen (id, i18nTitle, severity)
///   GET /warnings/{id}.geojson   → Polygone je Warnung
///
/// Die Gewichtung entspricht der Routing-Gewichtungslogik aus dem Konzept
/// (SafeRoute_v02.md §3): MoWaS 10, KATWARN 9, DWD/Hochwasser 8.
enum WarningSource {
  /// Bevölkerungsschutz des Bundes — das, was die NINA-App anzeigt.
  mowas('mowas', 'MoWaS', 10),
  katwarn('katwarn', 'KATWARN', 9),
  biwapp('biwapp', 'BIWAPP', 9),

  /// Unwetterwarnungen des Deutschen Wetterdienstes.
  dwd('dwd', 'DWD', 8),

  /// Länderübergreifendes Hochwasserportal.
  lhp('lhp', 'Hochwasser', 8),
  police('police', 'Polizei', 9);

  const WarningSource(this.feed, this.label, this.weight);

  /// Pfadsegment in der api31-URL.
  final String feed;

  /// Anzeigename in der UI und in der `source`-Spalte der Datenbank.
  final String label;

  /// Vertrauensgewicht laut Konzept — noch ohne Routing-Wirkung,
  /// aber bewusst hier hinterlegt statt verstreut im Code.
  final int weight;

  static WarningSource? byLabel(String label) {
    for (final source in values) {
      if (source.label == label) return source;
    }
    return null;
  }
}

/// CAP-Schweregrad einer Warnung (`severity` in mapData.json).
enum WarningSeverity {
  minor,
  moderate,
  severe,
  extreme,
  unknown;

  static WarningSeverity parse(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'minor':
        return WarningSeverity.minor;
      case 'moderate':
        return WarningSeverity.moderate;
      case 'severe':
        return WarningSeverity.severe;
      case 'extreme':
        return WarningSeverity.extreme;
      default:
        return WarningSeverity.unknown;
    }
  }

  /// Nur schwere Lagen werden aus der Route ausgeschlossen.
  ///
  /// Bewusst konservativ: Seit DWD und Hochwasserportal angebunden sind,
  /// liegen an einem normalen Sturmtag Warnpolygone über halb Deutschland.
  /// Würden die alle als `exclude_polygons` gehen, fände Valhalla gar keine
  /// Route mehr — die App wäre im Krisenfall nutzlos. Leichtere Warnungen
  /// erscheinen deshalb als Layer auf der Karte, ohne die Route zu sperren.
  bool get blocksRouting =>
      this == WarningSeverity.severe || this == WarningSeverity.extreme;
}
