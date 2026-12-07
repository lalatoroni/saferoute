import 'package:dio/dio.dart';
import '../models/route_result.dart';
import '../network/network_policy.dart';
import 'route_engine.dart';
import 'valhalla_protocol.dart';

/// Routing über einen erreichbaren Valhalla-Server (Phase 1).
///
/// Ab #17 nur noch eine von mehreren [RouteEngine]s; der [RoutePlanner]
/// entscheidet, welche zum Zug kommt.
class RoutingService implements RouteEngine {
  static const baseUrl = String.fromEnvironment(
    'VALHALLA_BASE_URL',
    defaultValue: 'http://localhost:8002',
  );

  final Dio dio;
  RoutingService({Dio? dio}) : dio = dio ?? createSafeDio();

  @override
  String get label => 'Routing-Server';

  /// [excludePolygons]: Gefahrenzonen als Ringe aus [lon, lat]-Paaren —
  /// Valhalla meidet die betroffenen Straßensegmente vollständig.
  @override
  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    try {
      final response = await dio.post(
        '$baseUrl/route',
        data: ValhallaProtocol.buildRequest(
          fromLon: fromLon,
          fromLat: fromLat,
          toLon: toLon,
          toLat: toLat,
          costing: costing,
          excludePolygons: excludePolygons,
        ),
      );
      return ValhallaProtocol.parseResponse(response.data);
    } catch (_) {
      return null;
    }
  }
}
