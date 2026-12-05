import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import '../data/tile_math.dart';
import '../data/tile_source.dart';
import '../database/tile_cache_store.dart';
import '../network/network_policy.dart';

/// Fortschritt eines Offline-Downloads.
class TileDownloadProgress {
  final int done;
  final int total;
  final int failed;
  final int bytes;
  final bool isComplete;

  const TileDownloadProgress({
    required this.done,
    required this.total,
    required this.failed,
    required this.bytes,
    required this.isComplete,
  });

  double get fraction => total == 0 ? 1 : done / total;
}

/// Lädt Kartenkacheln und legt sie lokal ab.
///
/// Eigene Implementierung statt `flutter_map_tile_caching`: das Paket steht
/// unter GPL-v3 und würde SafeRoute als Ganzes unter GPL-v3 stellen — die App
/// ist bewusst MIT-lizenziert (siehe SafeRoute_v02.md §11).
class OfflineMapService {
  /// Gleichzeitige Kachel-Requests. Bewusst niedrig: ein Kachelserver ist
  /// keine CDN-Attraktion, und im Krisenfall teilt sich der Download die
  /// Leitung mit dem Warn-Sync.
  static const _parallelRequests = 4;

  /// Zoomstufen des Offline-Pakets: 8 = Überblick, 14 = Straßennamen.
  static const minZoom = 8;
  static const maxZoom = 14;

  /// Puffer seitlich der Route.
  static const corridorRadiusKm = 8.0;

  final TileCacheStore store;
  final Dio dio;
  final String urlTemplate;

  OfflineMapService({
    required this.store,
    Dio? dio,
    this.urlTemplate = TileSource.url,
  }) : dio = dio ?? createSafeDio();

  /// Kacheln, die für [waypoints] (`[lon, lat]`) gesichert würden.
  Set<TileId> planCorridor(List<List<double>> waypoints) => corridorTiles(
        waypoints: waypoints,
        radiusKm: corridorRadiusKm,
        minZoom: minZoom,
        maxZoom: maxZoom,
      );

  /// Lädt [tiles] und schreibt sie in den lokalen Speicher.
  ///
  /// Bereits vorhandene Kacheln werden übersprungen, damit ein abgebrochener
  /// Download beim zweiten Versuch dort weitermacht, wo er aufgehört hat.
  Stream<TileDownloadProgress> download(Set<TileId> tiles) async* {
    if (!TileSource.allowsBulkDownload) {
      throw StateError(TileSource.bulkDownloadBlockedReason);
    }

    final queue = tiles.toList();
    var done = 0;
    var failed = 0;
    var bytes = 0;
    var next = 0;
    final buffer = <TileId, Uint8List>{};

    final controller = StreamController<TileDownloadProgress>();

    Future<void> flush() async {
      if (buffer.isEmpty) return;
      await store.putAll(Map.of(buffer));
      buffer.clear();
    }

    Future<void> worker() async {
      while (true) {
        final index = next++;
        if (index >= queue.length) return;
        final tile = queue[index];
        try {
          if (await store.contains(tile)) {
            done++;
          } else {
            final data = await _fetchTile(tile);
            buffer[tile] = data;
            bytes += data.lengthInBytes;
            done++;
            if (buffer.length >= 64) await flush();
          }
        } catch (_) {
          failed++;
        }
        controller.add(TileDownloadProgress(
          done: done,
          total: queue.length,
          failed: failed,
          bytes: bytes,
          isComplete: false,
        ));
      }
    }

    unawaited(
      Future.wait([
        for (var i = 0; i < _parallelRequests; i++) worker(),
      ]).then((_) async {
        await flush();
        controller.add(TileDownloadProgress(
          done: done,
          total: queue.length,
          failed: failed,
          bytes: bytes,
          isComplete: true,
        ));
        await controller.close();
      }).catchError((Object error) {
        controller.addError(error);
        controller.close();
      }),
    );

    yield* controller.stream;
  }

  Future<Uint8List> _fetchTile(TileId tile) async {
    final response = await dio.get<List<int>>(
      TileSource.tileUrl(tile.z, tile.x, tile.y, template: urlTemplate),
      options: Options(
        responseType: ResponseType.bytes,
        headers: const {'User-Agent': 'SafeRoute/1.0 (dev.saferoute.app)'},
      ),
    );
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw StateError('Leere Kachel ${tile.z}/${tile.x}/${tile.y}');
    }
    return Uint8List.fromList(data);
  }
}

/// Kachel-Provider für `flutter_map`, der zuerst den lokalen Speicher fragt.
///
/// Ohne Netz bleibt die Karte damit dort sichtbar, wo sie schon einmal geladen
/// wurde — das war in Phase 1 die größte Lücke zwischen Versprechen
/// („offline-fähig") und Umsetzung.
///
/// Ohne [store] (Speicher noch nicht offen oder defekt) lädt er nur über das
/// Netz — aber trotzdem über den geprüften Client. Sonst fiele `flutter_map`
/// auf seinen eigenen HTTP-Client zurück, an der Allowlist vorbei
/// (GUARDRAILS D2).
class CachedTileProvider extends TileProvider {
  final TileCacheStore? store;
  final Dio dio;

  CachedTileProvider({
    this.store,
    Dio? dio,
    super.headers,
  }) : dio = dio ?? createSafeDio();

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _CachedTileImage(
        tile: TileId(coordinates.z, coordinates.x, coordinates.y),
        url: getTileUrl(coordinates, options),
        store: store,
        dio: dio,
        headers: headers,
      );
}

class _CachedTileImage extends ImageProvider<_CachedTileImage> {
  final TileId tile;
  final String url;
  final TileCacheStore? store;
  final Dio dio;
  final Map<String, String> headers;

  const _CachedTileImage({
    required this.tile,
    required this.url,
    required this.store,
    required this.dio,
    required this.headers,
  });

  @override
  Future<_CachedTileImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _CachedTileImage key,
    ImageDecoderCallback decode,
  ) =>
      MultiFrameImageStreamCompleter(
        codec: _load(decode),
        scale: 1,
        debugLabel: url,
      );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final store = this.store;
    Uint8List? cached;
    if (store != null) {
      try {
        cached = await store.get(tile);
      } catch (_) {
        // Defekter Speicher darf die Karte nicht blockieren — dann online.
      }
    }
    if (cached != null) {
      return decode(await ui.ImmutableBuffer.fromUint8List(cached));
    }

    final response = await dio.get<List<int>>(
      url,
      options: Options(responseType: ResponseType.bytes, headers: headers),
    );
    final data = response.data;
    if (data == null || data.isEmpty) {
      throw NetworkImageLoadException(
        statusCode: response.statusCode ?? 0,
        uri: Uri.parse(url),
      );
    }

    final bytes = Uint8List.fromList(data);
    // Beim Betrachten gesehene Kacheln landen im Speicher — wer eine Region
    // einmal angeschaut hat, sieht sie später auch ohne Netz.
    if (store != null) {
      unawaited(store.put(tile, bytes).catchError((_) {}));
    }
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) =>
      other is _CachedTileImage && other.tile == tile && other.url == url;

  @override
  int get hashCode => Object.hash(tile, url);
}
