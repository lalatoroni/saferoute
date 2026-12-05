import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/route_result.dart';
import 'routing_service.dart';

/// SPIKE (Issue #13): Routing direkt auf dem Gerät über `valhalla-mobile`.
///
/// Gleiche Anfrage und gleiche Auswertung wie [RoutingService], nur ohne
/// Server: Start und Ziel verlassen das Gerät nicht (GUARDRAILS D3).
/// Die native Seite liegt in `android/app/src/main/kotlin/.../MainActivity.kt`.
/// Noch nicht im Kartenscreen verdrahtet — erst nach Auswertung des Spikes.
class OnDeviceRoutingService {
  static const defaultChannel = MethodChannel('saferoute/valhalla');

  final MethodChannel channel;

  const OnDeviceRoutingService({this.channel = defaultChannel});

  /// Lädt ein Valhalla-Kachelpaket (`.tar`, erzeugt mit
  /// `valhalla_build_extract`). `false`, wenn das nicht gelingt.
  Future<bool> configure({required String tileExtractPath}) async {
    try {
      final ok = await channel.invokeMethod<bool>(
        'configure',
        {'tileExtract': tileExtractPath},
      );
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<RouteResult?> route({
    required double fromLon,
    required double fromLat,
    required double toLon,
    required double toLat,
    String costing = 'auto',
    List<List<List<double>>> excludePolygons = const [],
  }) async {
    try {
      final raw = await channel.invokeMethod<String>(
        'route',
        jsonEncode(RoutingService.buildRequest(
          fromLon: fromLon,
          fromLat: fromLat,
          toLon: toLon,
          toLat: toLat,
          costing: costing,
          excludePolygons: excludePolygons,
        )),
      );
      if (raw == null) return null;
      return RoutingService.parseResponse(jsonDecode(raw));
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Speicherverbrauch der App laut Android (für die Spike-Messung).
  Future<Map<String, int>> memoryStats() async {
    try {
      final stats = await channel.invokeMapMethod<String, int>('memory');
      return stats ?? const {};
    } on PlatformException {
      return const {};
    } on MissingPluginException {
      return const {};
    }
  }
}
