import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../services/on_device_route_engine.dart';
import '../services/route_engine.dart';
import 'routing_manifest.dart';
import 'routing_package_installer.dart';

/// Installierte Routing-Pakete und die passenden Engines (Issue #17).
///
/// Reihenfolge für den `RoutePlanner`: Detailpakete zuerst (genauer),
/// dann das Hauptstraßen-Basispaket.
class RoutingPackages {
  final RoutingPackageInstaller installer;
  final Map<String, OnDeviceRouteEngine> _engines = {};
  List<InstalledPackage> _installed = const [];

  RoutingPackages(this.installer);

  /// Ablage im App-Support-Verzeichnis: wird nicht gesichert und nicht
  /// geteilt, ist aber dauerhaft (anders als der Cache).
  static Future<RoutingPackages> open() async {
    final base = await getApplicationSupportDirectory();
    final packages = RoutingPackages(
        RoutingPackageInstaller(root: Directory('${base.path}/routing')));
    await packages.refresh();
    return packages;
  }

  List<InstalledPackage> get installed => _installed;

  InstalledPackage? get basis =>
      _installed.where((p) => p.kind == PackageKind.basis).firstOrNull;

  Future<void> refresh() async {
    _installed = await installer.installedPackages();
  }

  /// Engines in Planungsreihenfolge; leer, wenn nichts installiert ist.
  List<RouteEngine> get engines {
    final ordered = [
      ..._installed.where((p) => p.kind == PackageKind.detail),
      ..._installed.where((p) => p.kind == PackageKind.basis),
    ];
    return [for (final p in ordered) _engineFor(p)];
  }

  OnDeviceRouteEngine _engineFor(InstalledPackage p) =>
      _engines.putIfAbsent(
        p.name,
        () => OnDeviceRouteEngine(
          label: labelOf(p),
          id: p.name,
          // Pfad jedes Mal frisch: Nach einem Update liegt eine neue Datei da.
          tilesPath: () async {
            final current = await installer.installed(p.name);
            return current?.tiles.path;
          },
        ),
      );

  /// Gibt ein Paket frei und löscht es.
  Future<void> remove(String name) async {
    await _engines.remove(name)?.release();
    await installer.remove(name);
    await refresh();
  }

  /// Vor einem Update: Valhalla darf die alte Datei nicht mehr offen halten.
  Future<void> releaseEngine(String name) async {
    await _engines[name]?.release();
  }

  static String labelOf(InstalledPackage p) => p.kind == PackageKind.basis
      ? 'Offline-Routing Hauptstraßen'
      : 'Offline-Routing Detail ${p.countries.join('/')}';
}
