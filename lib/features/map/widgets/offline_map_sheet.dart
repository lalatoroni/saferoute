import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/data/tile_math.dart';
import '../../../core/data/tile_source.dart';
import '../../../core/database/tile_cache_store.dart';
import '../../../core/services/offline_map_service.dart';

/// Sichert den Kartenkorridor entlang der berechneten Route.
///
/// Bewusst der Korridor statt ganz DACH: Das komplette Gebiet in fahrbarer
/// Auflösung sind mehrere GB — der Korridor ist in Minuten geladen und deckt
/// genau die Strecke ab, um die es geht.
class OfflineMapSheet extends StatefulWidget {
  final TileCacheStore store;
  final List<List<double>> waypoints;

  const OfflineMapSheet({
    super.key,
    required this.store,
    required this.waypoints,
  });

  @override
  State<OfflineMapSheet> createState() => _OfflineMapSheetState();
}

class _OfflineMapSheetState extends State<OfflineMapSheet> {
  static const _teal = Color(0xFF00CFA8);
  static const _orange = Color(0xFFFF6B35);
  static const _textMain = Color(0xFFE4EAF6);
  static const _textMid = Color(0xFF7A8CA0);
  static const _textDim = Color(0xFF3E4E60);

  late final OfflineMapService _service =
      OfflineMapService(store: widget.store);

  Set<TileId>? _planned;
  String? _planError;
  int _cachedTiles = 0;
  int _cachedBytes = 0;

  StreamSubscription<TileDownloadProgress>? _subscription;
  TileDownloadProgress? _progress;
  String? _downloadError;

  @override
  void initState() {
    super.initState();
    _plan();
    _refreshStats();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _plan() {
    try {
      setState(() => _planned = _service.planCorridor(widget.waypoints));
    } on TileBudgetExceeded catch (e) {
      setState(() => _planError = e.toString());
    }
  }

  Future<void> _refreshStats() async {
    final tiles = await widget.store.tileCount();
    final bytes = await widget.store.sizeBytes();
    if (!mounted) return;
    setState(() {
      _cachedTiles = tiles;
      _cachedBytes = bytes;
    });
  }

  void _start() {
    final planned = _planned;
    if (planned == null) return;
    setState(() {
      _downloadError = null;
      _progress = TileDownloadProgress(
        done: 0,
        total: planned.length,
        failed: 0,
        bytes: 0,
        isComplete: false,
      );
    });
    _subscription = _service.download(planned).listen(
      (progress) {
        if (!mounted) return;
        setState(() => _progress = progress);
        if (progress.isComplete) _refreshStats();
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() => _downloadError = error.toString());
      },
    );
  }

  Future<void> _clear() async {
    await widget.store.clear();
    await _refreshStats();
  }

  String _formatBytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Karte offline sichern',
                style: TextStyle(
                    color: _textMain,
                    fontSize: 22,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'Kartenausschnitt entlang der Route — damit die Karte auch '
              'ohne Netz sichtbar bleibt.',
              style: TextStyle(color: _textMid, fontSize: 13),
            ),
            const SizedBox(height: 20),
            _line('Bereits gesichert',
                '$_cachedTiles Kacheln · ${_formatBytes(_cachedBytes)}'),
            if (_planned != null)
              _line('Dieser Korridor', formatTileBudget(_planned!.length)),
            if (_planError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_planError!,
                    style: const TextStyle(color: _orange, fontSize: 13)),
              ),
            const SizedBox(height: 20),
            if (!TileSource.allowsBulkDownload)
              const Text(
                TileSource.bulkDownloadBlockedReason,
                style: TextStyle(color: _orange, fontSize: 13),
              )
            else ...[
              if (_progress != null) ...[
                LinearProgressIndicator(
                  value: _progress!.fraction,
                  backgroundColor: const Color(0xFF1A2234),
                  color: _teal,
                ),
                const SizedBox(height: 8),
                Text(
                  _progress!.isComplete
                      ? 'Fertig — ${_progress!.done} Kacheln gesichert'
                          '${_progress!.failed > 0 ? ', ${_progress!.failed} fehlgeschlagen' : ''}.'
                      : '${_progress!.done} von ${_progress!.total} Kacheln …',
                  style: const TextStyle(color: _textDim, fontSize: 13),
                ),
                const SizedBox(height: 12),
              ],
              if (_downloadError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_downloadError!,
                      style: const TextStyle(color: _orange, fontSize: 13)),
                ),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _teal,
                        foregroundColor: const Color(0xFF0C0F18),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _planned == null ||
                              (_progress != null && !_progress!.isComplete)
                          ? null
                          : _start,
                      child: const Text('Herunterladen'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: _textMid),
                    onPressed: _cachedTiles == 0 ? null : _clear,
                    child: const Text('Löschen'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: _textMid, fontSize: 14)),
            Text(value,
                style: const TextStyle(
                    color: _textMain,
                    fontSize: 14,
                    fontFamily: 'monospace')),
          ],
        ),
      );
}
