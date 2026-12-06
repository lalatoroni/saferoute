import '../models/route_result.dart';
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

  const RoutePlan({
    required this.route,
    required this.engineLabel,
    required this.blockingZones,
    required this.avoidsZones,
    required this.failedEngines,
  });

  bool get hasRoute => route != null;

  /// Eine Route ohne Umfahrung ist eine Warnung, keine Lösung (A3).
  bool get isWarning => route == null || !avoidsZones;

  String get statusText {
    if (route == null) {
      return 'Keine Route berechenbar — Routing nicht verfügbar.';
    }
    if (!avoidsZones) {
      return 'Achtung: Gefahrenzonen konnten nicht umfahren werden.';
    }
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

  Future<RoutePlan> plan({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    final zones = excludePolygons.where((r) => r.length >= 3).toList();
    final failed = <String>[];

    for (final engine in engines) {
      final route = await _safeRoute(
          engine, fromLon, fromLat, toLon, toLat, zones);
      if (route != null) {
        return RoutePlan(
          route: route,
          engineLabel: engine.label,
          blockingZones: zones.length,
          avoidsZones: true,
          failedEngines: List.unmodifiable(failed),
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
