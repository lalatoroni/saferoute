import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/route_result.dart';
import 'route_engine.dart';
import 'valhalla_protocol.dart';

/// Routing auf dem Gerät mit `valhalla-mobile` (Issue #17).
///
/// Start und Ziel verlassen das Gerät nicht (GUARDRAILS D3). Die Engine
/// öffnet ein Kachelpaket (`.tar`), das der `RoutingPackageInstaller` nach
/// Freigabe des Nutzers geladen hat. Fehlt das Paket, liefert sie `null`,
/// und der `RoutePlanner` fragt die nächste Engine.
///
/// Native Seite: Kanal `saferoute/valhalla` in
/// `android/app/src/main/kotlin/dev/saferoute/saferoute/MainActivity.kt`.
class OnDeviceRouteEngine implements RouteEngine {
  static const defaultChannel = MethodChannel('saferoute/valhalla');

  @override
  final String label;

  /// Kennung der Valhalla-Instanz auf der nativen Seite, z. B. der Paketname.
  final String id;

  /// Liefert den Pfad des installierten Kachelpakets oder `null`.
  final Future<String?> Function() tilesPath;

  final MethodChannel channel;

  OnDeviceRouteEngine({
    required this.label,
    required this.id,
    required this.tilesPath,
    this.channel = defaultChannel,
  });

  String? _configured;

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
      final path = await tilesPath();
      if (path == null) return null;
      if (path != _configured) {
        final ok = await channel.invokeMethod<bool>(
          'configure',
          {'id': id, 'tileExtract': path},
        );
        if (ok != true) return null;
        _configured = path;
      }
      final raw = await channel.invokeMethod<String>('route', {
        'id': id,
        'request': jsonEncode(ValhallaProtocol.buildRequest(
          fromLon: fromLon,
          fromLat: fromLat,
          toLon: toLon,
          toLat: toLat,
          costing: costing,
          excludePolygons: excludePolygons,
        )),
      });
      if (raw == null) return null;
      return ValhallaProtocol.parseResponse(jsonDecode(raw));
    } on PlatformException catch (e) {
      // „Kein Weg gefunden“ ist normal. Alles andere (Paket defekt, Instanz
      // weg): beim nächsten Mal neu öffnen.
      if (e.code != 'ROUTE') _configured = null;
      return null;
    } on MissingPluginException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Gibt das Paket auf der nativen Seite frei, z. B. vor dem Löschen.
  Future<void> release() async {
    _configured = null;
    try {
      await channel.invokeMethod<void>('release', {'id': id});
    } on PlatformException {
      // egal
    } on MissingPluginException {
      // egal
    }
  }
}
