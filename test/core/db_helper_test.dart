import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:saferoute/core/database/db_helper.dart';
import 'package:saferoute/core/models/danger_zone.dart';
import 'package:saferoute/core/models/warning_source.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('DbHelper', () {
    late DbHelper db;

    setUp(() async {
      db = DbHelper(dbPath: ':memory:');
      await db.init();
    });

    tearDown(() async => db.close());

    DangerZone zone(String id, String label) => DangerZone(
          id: id,
          source: 'NINA',
          polygon: [
            [8.0, 48.0],
            [8.1, 48.0],
            [8.1, 48.1],
          ],
          label: label,
          fetchedAt: DateTime(2026, 7, 16),
        );

    test('speichert und lädt DangerZones', () async {
      await db.replaceAllDangerZones([zone('test-1', 'Testgebiet')]);
      final loaded = await db.loadAllDangerZones();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'test-1');
      expect(loaded.first.source, 'NINA');
      expect(loaded.first.polygon.length, 3);
    });

    test('replaceAll entfernt aufgehobene Zonen', () async {
      await db.replaceAllDangerZones([
        zone('alt-1', 'Aufgehoben'),
        zone('alt-2', 'Auch aufgehoben'),
      ]);
      await db.replaceAllDangerZones([zone('neu-1', 'Aktuell')]);

      final loaded = await db.loadAllDangerZones();
      expect(loaded.length, 1);
      expect(loaded.first.id, 'neu-1');
      expect(loaded.first.label, 'Aktuell');
    });

    test('leere Liste leert den Bestand (keine aktiven Warnungen)', () async {
      await db.replaceAllDangerZones([zone('alt-1', 'Aufgehoben')]);
      await db.replaceAllDangerZones(const []);
      expect(await db.loadAllDangerZones(), isEmpty);
    });

    test('hält den Schweregrad über einen Speicherzyklus', () async {
      await db.replaceAllDangerZones([
        DangerZone(
          id: 'schwer',
          source: 'KATWARN',
          polygon: const [
            [8.0, 48.0],
            [8.1, 48.0],
            [8.1, 48.1],
          ],
          label: 'Großbrand',
          severity: WarningSeverity.extreme,
          fetchedAt: DateTime(2026, 7, 16),
        ),
      ]);

      final loaded = (await db.loadAllDangerZones()).single;
      expect(loaded.severity, WarningSeverity.extreme);
      expect(loaded.blocksRouting, isTrue);
      expect(loaded.source, 'KATWARN');
    });

    test('ohne Schweregrad wird nicht geroutet-gesperrt', () async {
      await db.replaceAllDangerZones([zone('ohne', 'Unbekannt')]);
      final loaded = (await db.loadAllDangerZones()).single;
      expect(loaded.severity, WarningSeverity.unknown);
      expect(loaded.blocksRouting, isFalse);
    });
  });

  group('DbHelper Migration v1 → v2', () {
    test('behält Warnungen aus der Version ohne severity-Spalte', () async {
      final path = '${await databaseFactory.getDatabasesPath()}/migrate.db';
      await databaseFactory.deleteDatabase(path);

      // Schema wie in Version 1 — ohne severity.
      final old = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute('''
            CREATE TABLE danger_zones (
              id TEXT PRIMARY KEY,
              source TEXT NOT NULL,
              polygon TEXT NOT NULL,
              label TEXT NOT NULL,
              fetched_at TEXT NOT NULL
            )
          '''),
        ),
      );
      await old.insert('danger_zones', {
        'id': 'alt-1',
        'source': 'NINA',
        'polygon': '[[8.0,48.0],[8.1,48.0],[8.1,48.1]]',
        'label': 'Aus Version 1',
        'fetched_at': DateTime(2026, 7, 16).toIso8601String(),
      });
      await old.close();

      final db = DbHelper(dbPath: path);
      await db.init();
      final loaded = await db.loadAllDangerZones();
      await db.close();

      expect(loaded.length, 1);
      expect(loaded.first.label, 'Aus Version 1');
      expect(loaded.first.severity, WarningSeverity.unknown);
    });
  });
}
