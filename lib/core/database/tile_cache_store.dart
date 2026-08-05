import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../data/tile_math.dart';

/// Lokaler Kachelspeicher für die Offline-Karte.
///
/// Bewusst eine eigene Datenbankdatei: Kachel-Blobs gehen schnell in die
/// Hunderte MB und würden sonst bei jedem Warn-Sync mit durch dieselbe
/// SQLite-Datei laufen.
class TileCacheStore {
  final String dbPath;
  Database? _db;

  TileCacheStore({this.dbPath = 'saferoute_tiles.db'});

  Future<void> init() async {
    if (_db != null) return;
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE tiles (
          z INTEGER NOT NULL,
          x INTEGER NOT NULL,
          y INTEGER NOT NULL,
          bytes BLOB NOT NULL,
          fetched_at TEXT NOT NULL,
          PRIMARY KEY (z, x, y)
        )
      '''),
    );
  }

  Future<Uint8List?> get(TileId tile) async {
    final rows = await _db!.query(
      'tiles',
      columns: ['bytes'],
      where: 'z = ? AND x = ? AND y = ?',
      whereArgs: [tile.z, tile.x, tile.y],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['bytes'] as Uint8List;
  }

  Future<bool> contains(TileId tile) async {
    final rows = await _db!.query(
      'tiles',
      columns: ['z'],
      where: 'z = ? AND x = ? AND y = ?',
      whereArgs: [tile.z, tile.x, tile.y],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> put(TileId tile, Uint8List bytes) async {
    await _db!.insert(
      'tiles',
      {
        'z': tile.z,
        'x': tile.x,
        'y': tile.y,
        'bytes': bytes,
        'fetched_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> putAll(Map<TileId, Uint8List> tiles) async {
    if (tiles.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    tiles.forEach((tile, bytes) {
      batch.insert(
        'tiles',
        {
          'z': tile.z,
          'x': tile.x,
          'y': tile.y,
          'bytes': bytes,
          'fetched_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    await batch.commit(noResult: true);
  }

  Future<int> tileCount() async =>
      Sqflite.firstIntValue(
        await _db!.rawQuery('SELECT COUNT(*) FROM tiles'),
      ) ??
      0;

  Future<int> sizeBytes() async =>
      Sqflite.firstIntValue(
        await _db!.rawQuery('SELECT COALESCE(SUM(LENGTH(bytes)), 0) FROM tiles'),
      ) ??
      0;

  Future<void> clear() async => _db!.delete('tiles');

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
