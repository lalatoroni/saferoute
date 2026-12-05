import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/models/situation_status.dart';
import 'package:saferoute/core/models/warning_source.dart';

void main() {
  // Feste Uhr: 05.12.2026, 18:00 Uhr.
  final now = DateTime(2026, 12, 5, 18);

  SituationStatus status({
    Duration? age,
    List<WarningSource> failed = const [],
  }) =>
      SituationStatus(
        lastSync: age == null ? null : now.subtract(age),
        failedSources: failed,
        now: now,
      );

  group('GUARDRAILS A2 – Alter der Warndaten', () {
    test('unter 30 Min. ist frisch, grün und ohne Meldung', () {
      final s = status(age: const Duration(minutes: 29));
      expect(s.freshness, DataFreshness.fresh);
      expect(s.level, StatusLevel.ok);
      expect(s.messages, isEmpty);
    });

    test('ab 30 Min. gelb mit Uhrzeit des Datenstands', () {
      final s = status(age: const Duration(minutes: 30));
      expect(s.freshness, DataFreshness.aging);
      expect(s.level, StatusLevel.caution);
      expect(s.messages.single.text, contains('17:30'));
      expect(s.messages.single.level, StatusLevel.caution);
    });

    test('genau 6 Std. ist noch gelb', () {
      final s = status(age: const Duration(hours: 6));
      expect(s.freshness, DataFreshness.aging);
      expect(s.level, StatusLevel.caution);
    });

    test('über 6 Std. rot mit Hinweis „nicht aktuell"', () {
      final s = status(age: const Duration(hours: 6, minutes: 1));
      expect(s.freshness, DataFreshness.stale);
      expect(s.level, StatusLevel.critical);
      expect(s.messages.single.text, contains('11:59'));
      expect(s.messages.single.text, contains('nicht aktuell'));
    });

    test('Datenstand vom Vortag nennt das Datum', () {
      final s = status(age: const Duration(hours: 20));
      expect(s.messages.single.text, contains('04.12. 22:00'));
    });

    test('ohne Datenstand rot: Lage unbekannt', () {
      final s = status();
      expect(s.freshness, DataFreshness.none);
      expect(s.level, StatusLevel.critical);
      expect(s.syncLabel, 'kein Sync');
      expect(s.messages.single.text, contains('Lage unbekannt'));
    });

    test('Label in Minuten, Stunden und Tagen', () {
      expect(status(age: const Duration(seconds: 30)).syncLabel,
          'gerade eben');
      expect(status(age: const Duration(minutes: 45)).syncLabel,
          'vor 45 Min.');
      expect(status(age: const Duration(hours: 3)).syncLabel, 'vor 3 Std.');
      expect(status(age: const Duration(hours: 25)).syncLabel, 'vor 1 Tag');
      expect(status(age: const Duration(hours: 50)).syncLabel,
          'vor 2 Tagen');
    });
  });

  group('GUARDRAILS A4 – Quellenausfall', () {
    test('1–2 Ausfälle: gelb, Lage unvollständig', () {
      final s = status(
        age: const Duration(minutes: 5),
        failed: const [WarningSource.dwd, WarningSource.lhp],
      );
      expect(s.hasLimitedReliability, isFalse);
      expect(s.level, StatusLevel.caution);
      expect(s.messages.single.text,
          'DWD, Hochwasser nicht erreichbar — Lage unvollständig.');
    });

    test('ab 3 Ausfällen: rot, Route eingeschränkt verlässlich', () {
      final s = status(
        age: const Duration(minutes: 5),
        failed: const [
          WarningSource.dwd,
          WarningSource.lhp,
          WarningSource.police,
        ],
      );
      expect(s.hasLimitedReliability, isTrue);
      expect(s.level, StatusLevel.critical);
      expect(s.messages.single.text, contains('3 von 6'));
      expect(s.messages.single.text, contains('eingeschränkt verlässlich'));
    });

    test('alle Quellen ausgefallen: Totalausfall wird benannt', () {
      final s = status(
        age: const Duration(minutes: 5),
        failed: WarningSource.values,
      );
      expect(s.level, StatusLevel.critical);
      expect(s.messages.single.text, contains('Keine Warnquelle erreichbar'));
    });

    test('die schlechtere Stufe gewinnt, beide Meldungen bleiben', () {
      final s = status(
        age: const Duration(hours: 7),
        failed: const [WarningSource.dwd],
      );
      expect(s.freshnessLevel, StatusLevel.critical);
      expect(s.sourcesLevel, StatusLevel.caution);
      expect(s.level, StatusLevel.critical);
      expect(s.messages.length, 2);
    });
  });
}
