import '../data/geo.dart';
import '../models/route_result.dart';
import 'first_mile.dart';
import 'route_engine.dart';

/// Ergebnis einer Routenplanung samt ehrlicher Einordnung (GUARDRAILS A3).
class RoutePlan {
  final RouteResult? route;

  /// Engine, die die Route geliefert hat; `null` ohne Route.
  final String? engineLabel;

  /// Anzahl der Gefahrenzonen, die umfahren werden sollten.
  final int blockingZones;

  /// `true`, wenn die Route die Gefahrenzonen umfährt (oder keine gab).
  final bool avoidsZones;

  /// Engines, die vor der genutzten keine Route geliefert haben.
  final List<String> failedEngines;

  /// Luftlinie von der Position zum Einstieg ins Straßennetz (A10, A11).
  final FirstMile? firstMile;

  const RoutePlan({
    required this.route,
    required this.engineLabel,
    required this.blockingZones,
    required this.avoidsZones,
    required this.failedEngines,
    this.firstMile,
  });

  bool get hasRoute => route != null;

  /// Eine Route ohne Umfahrung ist eine Warnung, keine Lösung (A3). Ebenso
  /// eine erste Meile durch oder in eine Gefahrenzone (A11).
  bool get isWarning =>
      route == null || !avoidsZones || (firstMile?.isWarning ?? false);

  String get statusText {
    if (route == null) {
      return 'Keine Route berechenbar — Routing nicht verfügbar.';
    }
    if (!avoidsZones) {
      return 'Achtung: Gefahrenzonen konnten nicht umfahren werden.';
    }
    final firstMileWarning = firstMile?.warningText;
    if (firstMileWarning != null) return firstMileWarning;
    if (blockingZones == 0) {
      return 'Keine sperrenden Gefahrenzonen. Nur Behördendaten.';
    }
    return 'Route umfährt $blockingZones '
        'Gefahrenzone${blockingZones == 1 ? '' : 'n'}.';
  }
}

/// Fragt die [engines] in Reihenfolge ab (Issue #17).
///
/// Sicherheit vor Bequemlichkeit: Erst bekommt **jede** Engine die Chance,
/// die Gefahrenzonen zu umfahren. Erst wenn keine das schafft, wird ohne
/// Sperren gerechnet — und das Ergebnis als Warnung markiert (A3).
/// Eine Route, die Zonen meidet, schlägt also immer eine bevorzugte Engine,
/// die sie nicht meidet.
class RoutePlanner {
  final List<RouteEngine> engines;

  const RoutePlanner(this.engines);

  /// Abstände der Ersatz-Startpunkte, wenn der Einstieg in einer
  /// Gefahrenzone liegt (A11): erst nah, dann weiter weg.
  static const entrySearchRadiiKm = [1.0, 2.0, 5.0];
  static const entrySearchBearings = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0];

  Future<RoutePlan> plan({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    final zones = excludePolygons.where((r) => r.length >= 3).toList();
    final from = [fromLon, fromLat];
    final failed = <String>[];

    for (final engine in engines) {
      var route = await _safeRoute(
          engine, fromLon, fromLat, toLon, toLat, zones);
      if (route != null) {
        if (_entryInZone(route, zones)) {
          route = await _entryOutsideZones(
                  engine, from, toLon, toLat, zones) ??
              route;
        }
        return RoutePlan(
          route: route,
          engineLabel: engine.label,
          blockingZones: zones.length,
          avoidsZones: true,
          failedEngines: List.unmodifiable(failed),
          firstMile: FirstMile.of(from, route.waypoints, zones),
        );
      }
      failed.add(engine.label);
    }

    if (zones.isNotEmpty) {
      for (final engine in engines) {
        final route =
            await _safeRoute(engine, fromLon, fromLat, toLon, toLat, const []);
        if (route != null) {
          return RoutePlan(
            route: route,
            engineLabel: engine.label,
            blockingZones: zones.length,
            avoidsZones: false,
            failedEngines: List.unmodifiable(failed),
            firstMile: FirstMile.of(from, route.waypoints, zones),
          );
        }
      }
    }

    return RoutePlan(
      route: null,
      engineLabel: null,
      blockingZones: zones.length,
      avoidsZones: false,
      failedEngines: List.unmodifiable(failed),
    );
  }

  bool _entryInZone(RouteResult route, List<List<List<double>>> zones) =>
      route.waypoints.isNotEmpty &&
      zones.any((z) => pointInRing(route.waypoints.first, z));

  /// A11: Liegt der Einstieg in einer Gefahrenzone, startet die Suche von
  /// Ersatzpunkten rund um die Position. Gewählt wird im nächsten Ring, der
  /// überhaupt einen Treffer hat, der Einstieg mit der kürzesten Luftlinie.
  /// Fest vorgegebene Reihenfolge, damit das Ergebnis reproduzierbar ist.
  Future<RouteResult?> _entryOutsideZones(
    RouteEngine engine,
    List<double> from,
    double toLon,
    double toLat,
    List<List<List<double>>> zones,
  ) async {
    for (final radius in entrySearchRadiiKm) {
      RouteResult? best;
      var bestKm = double.infinity;
      for (final bearing in entrySearchBearings) {
        final seed = offsetKm(from, radius, bearing);
        if (zones.any((z) => pointInRing(seed, z))) continue;
        final route = await _safeRoute(
            engine, seed[0], seed[1], toLon, toLat, zones);
        if (route == null || _entryInZone(route, zones)) continue;
        final km = distanceKm(from, route.waypoints.first);
        if (km < bestKm) {
          best = route;
          bestKm = km;
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  // Engines sollen nicht werfen; falls doch, zählt das als „keine Route“.
  Future<RouteResult?> _safeRoute(
    RouteEngine engine,
    double fromLon,
    double fromLat,
    double toLon,
    double toLat,
    List<List<List<double>>> zones,
  ) async {
    try {
      return await engine.route(
        fromLon: fromLon,
        fromLat: fromLat,
        toLon: toLon,
        toLat: toLat,
        excludePolygons: zones,
      );
    } catch (_) {
      return null;
    }
  }
}
