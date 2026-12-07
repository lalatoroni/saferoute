import '../models/route_result.dart';

/// Eine Quelle für Routen: Hauptstraßen-Paket oder Detailpaket auf dem
/// Gerät (Issue #17).
///
/// Vertrag: `null`, wenn keine Route möglich ist (nicht erreichbar, kein
/// Paket, keine Straße). Eine Engine wirft nie.
abstract interface class RouteEngine {
  /// Anzeigename, z. B. „Offline-Routing Hauptstraßen“.
  String get label;

  /// [excludePolygons]: Gefahrenzonen als Ringe aus [lon, lat]-Paaren, die
  /// die Route nicht berühren darf.
  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  });
}
