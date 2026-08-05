import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/data/tile_math.dart';
import 'package:saferoute/core/database/tile_cache_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('TileCacheStore', () {
    late TileCacheStore store;

    setUp(() async {
      store = TileCacheStore(dbPath: inMemoryDatabasePath);
      await store.init();
    });

    tearDown(() async => store.close());

    Uint8List bytes(int length) =>
        Uint8List.fromList(List.filled(length, 0x89));

    const tile = TileId(12, 2185, 1421);

    test('speichert und liefert eine Kachel zurück', () async {
      await store.put(tile, bytes(64));

      final loaded = await store.get(tile);
      expect(loaded, isNotNull);
      expect(loaded!.length, 64);
      expect(await store.contains(tile), isTrue);
    });

    test('unbekannte Kachel liefert null statt zu werfen', () async {
      expect(await store.get(const TileId(9, 1, 1)), isNull);
      expect(await store.contains(const TileId(9, 1, 1)), isFalse);
    });

    test('unterscheidet Kacheln nach Zoomstufe', () async {
      await store.put(const TileId(12, 5, 5), bytes(10));
      await store.put(const TileId(13, 5, 5), bytes(20));

      expect((await store.get(const TileId(12, 5, 5)))!.length, 10);
      expect((await store.get(const TileId(13, 5, 5)))!.length, 20);
      expect(await store.tileCount(), 2);
    });

    test('überschreibt dieselbe Kachel, statt sie zu duplizieren', () async {
      await store.put(tile, bytes(10));
      await store.put(tile, bytes(30));

      expect(await store.tileCount(), 1);
      expect((await store.get(tile))!.length, 30);
    });

    test('putAll schreibt einen ganzen Stapel', () async {
      await store.putAll({
        const TileId(10, 1, 1): bytes(5),
        const TileId(10, 1, 2): bytes(7),
        const TileId(10, 2, 1): bytes(9),
      });

      expect(await store.tileCount(), 3);
      expect(await store.sizeBytes(), 21);
    });

    test('putAll auf leerem Stapel ist ein No-op', () async {
      await store.putAll(const {});
      expect(await store.tileCount(), 0);
    });

    test('clear gibt den Speicher wieder frei', () async {
      await store.put(tile, bytes(100));
      await store.clear();

      expect(await store.tileCount(), 0);
      expect(await store.sizeBytes(), 0);
      expect(await store.get(tile), isNull);
    });
  });
}
