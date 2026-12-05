import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/models/situation_status.dart';
import 'package:saferoute/core/models/warning_source.dart';
import 'package:saferoute/features/map/widgets/official_notice.dart';
import 'package:saferoute/features/map/widgets/situation_status_view.dart';

void main() {
  final now = DateTime(2026, 12, 5, 18);

  Future<void> pump(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));

  Widget statusView(SituationStatus s) => Column(
        children: [SyncIndicator(status: s), SituationMessages(status: s)],
      );

  Color? dotColor(WidgetTester tester) {
    final dot = tester.widget<Container>(find.byKey(const Key('sync-dot')));
    return (dot.decoration as BoxDecoration?)?.color;
  }

  testWidgets('A1: Hinweis auf amtliche Anweisungen ist sichtbar',
      (tester) async {
    await pump(tester, const OfficialNotice());
    expect(find.text(OfficialNotice.text), findsOneWidget);
    expect(find.textContaining('amtlichen Anweisungen'), findsOneWidget);
    expect(find.byType(IconButton), findsNothing,
        reason: 'Der Hinweis darf nicht wegklickbar sein');
  });

  testWidgets('A2: frische Daten — grüner Punkt, keine Warnzeile',
      (tester) async {
    await pump(
      tester,
      statusView(SituationStatus(
        lastSync: now.subtract(const Duration(minutes: 5)),
        failedSources: const [],
        now: now,
      )),
    );
    expect(dotColor(tester), statusColor(StatusLevel.ok));
    expect(find.text('vor 5 Min.'), findsOneWidget);
    expect(find.byType(Text), findsOneWidget);
  });

  testWidgets('A2: alte Daten — roter Punkt und Warnzeile', (tester) async {
    await pump(
      tester,
      statusView(SituationStatus(
        lastSync: now.subtract(const Duration(hours: 8)),
        failedSources: const [],
        now: now,
      )),
    );
    expect(dotColor(tester), statusColor(StatusLevel.critical));
    expect(find.textContaining('nicht aktuell'), findsOneWidget);
  });

  testWidgets('A4: drei ausgefallene Quellen — rote Warnzeile',
      (tester) async {
    await pump(
      tester,
      statusView(SituationStatus(
        lastSync: now.subtract(const Duration(minutes: 2)),
        failedSources: const [
          WarningSource.dwd,
          WarningSource.lhp,
          WarningSource.police,
        ],
        now: now,
      )),
    );
    expect(dotColor(tester), statusColor(StatusLevel.critical));
    expect(find.textContaining('eingeschränkt verlässlich'), findsOneWidget);
  });
}
