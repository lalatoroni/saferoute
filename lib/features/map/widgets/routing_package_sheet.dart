import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../core/routing/routing_manifest.dart';
import '../../../core/routing/routing_package_installer.dart';
import '../../../core/routing/routing_packages.dart';

/// Offline-Routing einrichten (Issue #17).
///
/// Nichts wird ohne Tippen geladen: Erst das Öffnen dieses Fensters holt die
/// Paketliste, erst der Knopf mit der Größe lädt das Paket.
class RoutingPackageSheet extends StatefulWidget {
  final RoutingPackages packages;

  /// Für Tests austauschbar; Standard: Manifest von der festen Adresse.
  final Future<RoutingManifest> Function()? loadManifest;

  const RoutingPackageSheet({
    super.key,
    required this.packages,
    this.loadManifest,
  });

  @override
  State<RoutingPackageSheet> createState() => _RoutingPackageSheetState();
}

class _RoutingPackageSheetState extends State<RoutingPackageSheet> {
  static const _teal = Color(0xFF00CFA8);
  static const _orange = Color(0xFFFF6B35);
  static const _textMain = Color(0xFFE4EAF6);
  static const _textMid = Color(0xFF7A8CA0);
  static const _textDim = Color(0xFF3E4E60);

  RoutingManifest? _manifest;
  String? _manifestError;

  /// Paket, das gerade lädt, und sein Fortschritt.
  String? _busy;
  InstallProgress? _progress;
  CancelToken? _cancel;
  StreamSubscription<InstallProgress>? _subscription;

  /// Letzter Fehler und das Paket, zu dem er gehört.
  String? _error;
  String? _errorPackage;

  @override
  void initState() {
    super.initState();
    _loadManifest();
  }

  @override
  void dispose() {
    _cancel?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _loadManifest() async {
    setState(() {
      _manifest = null;
      _manifestError = null;
    });
    try {
      final load = widget.loadManifest ??
          () => widget.packages.installer.fetchManifest();
      final manifest = await load();
      if (mounted) setState(() => _manifest = manifest);
    } on InstallException catch (e) {
      if (mounted) setState(() => _manifestError = e.message);
    }
  }

  void _install(RoutingPackage package) {
    final manifest = _manifest;
    if (manifest == null || _busy != null) return;
    final cancel = CancelToken();
    setState(() {
      _busy = package.name;
      _error = null;
      _errorPackage = package.name;
      _cancel = cancel;
      _progress = InstallProgress(InstallPhase.download, 0, package.size);
    });
    // Valhalla darf die alte Datei beim Update nicht offen halten.
    final release = widget.packages.releaseEngine(package.name);
    _subscription = Stream.fromFuture(release)
        .asyncExpand((_) => widget.packages.installer
            .install(manifest, package, cancel: cancel))
        .listen(
      (p) {
        if (mounted) setState(() => _progress = p);
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _busy = null;
          _progress = null;
          _error = cancel.isCancelled
              ? 'Abgebrochen. Beim nächsten Mal geht es dort weiter.'
              : (e is InstallException ? e.message : 'Fehler beim Laden.');
        });
      },
      onDone: () async {
        await widget.packages.refresh();
        if (!mounted) return;
        setState(() {
          _busy = null;
          _progress = null;
        });
      },
      cancelOnError: true,
    );
  }

  /// Detailpakete sind groß: Erst nach ausdrücklicher Bestätigung laden.
  Future<void> _confirmAndInstall(RoutingPackage package) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0F1320),
        title: Text('${formatMb(package.size)} laden?',
            style: const TextStyle(color: _textMain)),
        content: Text(
          'Detailpaket ${countryList(package.countries)}: '
          '${formatMb(package.size)} Download, belegt danach '
          '${formatMb(package.unpackedSize)}.\n\n'
          'Am besten im WLAN. Ein Abbruch ist kein Problem: Beim nächsten '
          'Mal geht es dort weiter.\n\n'
          'GitHub sieht dabei, für welches Land du das Paket lädst.',
          style: const TextStyle(color: _textMid, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(foregroundColor: _textMid),
            child: const Text('Nein'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: _teal),
            child: const Text('Ja, laden'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) _install(package);
  }

  Future<void> _remove(String name) async {
    await widget.packages.remove(name);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final manifest = _manifest;
    final installedDetails = widget.packages.installed
        .where((p) => p.kind == PackageKind.detail)
        .toList();
    // Angebotene Detailpakete plus installierte, die nicht mehr angeboten
    // werden (bleiben löschbar).
    final detailNames = {
      ...?manifest?.details.map((p) => p.name),
      ...installedDetails.map((p) => p.name),
    }.toList()
      ..sort();

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Offline-Routing',
                style: TextStyle(
                    color: _textMain,
                    fontSize: 22,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Mit dem Paket berechnet SafeRoute Routen auf diesem Gerät. '
              'Start und Ziel verlassen das Gerät dann nicht.',
              style: TextStyle(color: _textMid, fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (manifest == null && _manifestError != null) ...[
              Text(_manifestError!,
                  style: const TextStyle(color: _orange, fontSize: 13)),
              TextButton(
                onPressed: _loadManifest,
                style: TextButton.styleFrom(foregroundColor: _teal),
                child: const Text('Erneut versuchen'),
              ),
            ] else if (manifest == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Lade Paketliste …',
                    style: TextStyle(color: _textDim, fontSize: 13)),
              ),
            ..._packageSection(
              title: 'Hauptstraßen Deutschland, Österreich, Schweiz',
              description: 'Autobahnen bis Landesstraßen. Den Weg zur '
                  'nächsten Hauptstraße zeigt die App nur als Richtung.',
              installed: widget.packages.basis,
              offered: manifest?.basis,
              onInstall: _install,
            ),
            if (detailNames.isNotEmpty) ...[
              const Divider(color: Color(0xFF1A2234), height: 32),
              const Text('Detailpakete (optional)',
                  style: TextStyle(
                      color: _textMain,
                      fontSize: 17,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'Jede Straße eines Landes, auch die erste Meile. Groß, daher '
                'nur auf deinen Wunsch. SafeRoute lädt sie nie von selbst.',
                style: TextStyle(color: _textMid, fontSize: 13),
              ),
              for (final name in detailNames) ...[
                const SizedBox(height: 16),
                ..._detailSection(name, manifest, installedDetails),
              ],
            ],
            const SizedBox(height: 16),
            const Text(
              'Download von GitHub (Microsoft). GitHub sieht deine IP-Adresse, '
              'aber nicht deinen Standort: Das Basispaket ist für alle gleich.\n'
              'Kartendaten © OpenStreetMap-Mitwirkende (ODbL). Die Pakete '
              'kennen keine Sperrungen nach ihrem Stand.',
              style: TextStyle(color: _textDim, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _detailSection(
    String name,
    RoutingManifest? manifest,
    List<InstalledPackage> installed,
  ) {
    final offered = manifest?.details.where((p) => p.name == name).firstOrNull;
    final have = installed.where((p) => p.name == name).firstOrNull;
    final countries = offered?.countries ?? have?.countries ?? const [];
    return _packageSection(
      title: 'Detail ${countryList(countries)}',
      description: null,
      installed: have,
      offered: offered,
      onInstall: _confirmAndInstall,
    );
  }

  List<Widget> _packageSection({
    required String title,
    required String? description,
    required InstalledPackage? installed,
    required RoutingPackage? offered,
    required void Function(RoutingPackage) onInstall,
  }) {
    final name = offered?.name ?? installed?.name;
    final busy = _busy != null && _busy == name;

    return [
      Text(title,
          style: const TextStyle(
              color: _textMain, fontSize: 15, fontWeight: FontWeight.w600)),
      if (description != null) ...[
        const SizedBox(height: 4),
        Text(description,
            style: const TextStyle(color: _textMid, fontSize: 13)),
      ],
      const SizedBox(height: 12),
      if (installed != null)
        _line('Installiert', 'Stand ${formatDate(installed.osmDate)}'),
      if (offered != null) ...[
        _line('Verfügbar', 'Stand ${formatDate(offered.osmDate)}'),
        _line('Download', formatMb(offered.size)),
        _line('Speicherbedarf', formatMb(offered.unpackedSize)),
      ],
      if (busy && _progress != null) ...[
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _progress!.phase == InstallPhase.download
              ? _progress!.fraction
              : null,
          backgroundColor: const Color(0xFF1A2234),
          color: _teal,
        ),
        const SizedBox(height: 6),
        Text(_progressText(_progress!),
            style: const TextStyle(color: _textDim, fontSize: 13)),
      ],
      if (_error != null && _errorPackage == name)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!,
              style: const TextStyle(color: _orange, fontSize: 13)),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
              child: _primaryButton(installed, offered, busy, onInstall)),
          if (installed != null && !busy) ...[
            const SizedBox(width: 12),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: _textMid),
              onPressed: _busy != null ? null : () => _remove(installed.name),
              child: const Text('Löschen'),
            ),
          ],
        ],
      ),
    ];
  }

  Widget _primaryButton(
    InstalledPackage? installed,
    RoutingPackage? offered,
    bool busy,
    void Function(RoutingPackage) onInstall,
  ) {
    if (busy) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: _textMid,
          minimumSize: const Size(0, 48),
        ),
        onPressed: _progress?.phase == InstallPhase.download
            ? () => _cancel?.cancel()
            : null,
        child: const Text('Abbrechen'),
      );
    }
    final upToDate =
        installed != null && offered != null && installed.isCurrent(offered);
    final String label;
    if (offered == null) {
      label = installed != null ? 'Installiert' : 'Laden';
    } else if (upToDate) {
      label = 'Aktuell';
    } else {
      label = '${installed == null ? 'Laden' : 'Aktualisieren'} '
          '(${formatMb(offered.size)})';
    }
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: _teal,
        foregroundColor: const Color(0xFF0C0F18),
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: offered == null || upToDate || _busy != null
          ? null
          : () => onInstall(offered),
      child: Text(label),
    );
  }

  String _progressText(InstallProgress p) => switch (p.phase) {
        InstallPhase.download =>
          '${formatMb(p.received)} von ${formatMb(p.total)} geladen …',
        InstallPhase.verify => 'Prüfe Datei …',
        InstallPhase.unpack => 'Prüfe und entpacke Paket …',
        InstallPhase.done => 'Fertig.',
      };

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: _textMid, fontSize: 14)),
            Text(value,
                style: const TextStyle(
                    color: _textMain, fontSize: 14, fontFamily: 'monospace')),
          ],
        ),
      );
}

const _countryNames = {'DE': 'Deutschland', 'AT': 'Österreich', 'CH': 'Schweiz'};

String countryList(List<String> codes) =>
    codes.map((c) => _countryNames[c] ?? c).join(', ');

String formatMb(int bytes) => '${(bytes / 1e6).round()} MB';

String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.'
    '${d.year}';
