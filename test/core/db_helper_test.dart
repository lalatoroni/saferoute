import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:saferoute/core/database/db_helper.dart';
import 'package:saferoute/core/models/danger_zone.dart';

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
  });
}
