import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/danger_zone.dart';
import '../models/warning_source.dart';

class DbHelper {
  final String dbPath;
  Database? _db;

  DbHelper({this.dbPath = 'saferoute.db'});

  Future<void> init() async {
    _db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) => db.execute('''
        CREATE TABLE danger_zones (
          id TEXT PRIMARY KEY,
          source TEXT NOT NULL,
          polygon TEXT NOT NULL,
          label TEXT NOT NULL,
          severity TEXT NOT NULL DEFAULT 'unknown',
          fetched_at TEXT NOT NULL
        )
      '''),
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          // v1 kannte nur NINA ohne Schweregrad. Bestehende Zeilen bleiben
          // erhalten und laufen als 'unknown' — der nächste Sync ersetzt sie.
          await db.execute(
            "ALTER TABLE danger_zones ADD COLUMN severity TEXT "
            "NOT NULL DEFAULT 'unknown'",
          );
        }
      },
    );
  }

  /// Ersetzt den kompletten Bestand atomar — aufgehobene Warnungen
  /// verschwinden damit aus dem Cache, statt ewig zu akkumulieren.
  Future<void> replaceAllDangerZones(List<DangerZone> zones) async {
    final batch = _db!.batch();
    batch.delete('danger_zones');
    for (final zone in zones) {
      batch.insert(
        'danger_zones',
        {
          'id': zone.id,
          'source': zone.source,
          'polygon': jsonEncode(zone.polygon),
          'label': zone.label,
          'severity': zone.severity.name,
          'fetched_at': zone.fetchedAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<DangerZone>> loadAllDangerZones() async {
    final rows = await _db!.query('danger_zones');
    return rows.map((row) => DangerZone(
      id: row['id'] as String,
      source: row['source'] as String,
      polygon: (jsonDecode(row['polygon'] as String) as List)
          .map((p) => (p as List).map((v) => (v as num).toDouble()).toList())
          .toList(),
      label: row['label'] as String,
      severity: WarningSeverity.parse(row['severity'] as String?),
      fetchedAt: DateTime.parse(row['fetched_at'] as String),
    )).toList();
  }

  Future<void> close() async => _db?.close();
}
