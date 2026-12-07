import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:saferoute/features/onboarding/onboarding_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('zeigt Trust-Statement und Button', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    expect(find.text('Ich bin dabei'), findsOneWidget);
    expect(find.textContaining('nie wissen'), findsWidgets);
  });

  testWidgets('Button navigiert zum nächsten Screen', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    await tester.ensureVisible(find.text('Ich bin dabei'));
    await tester.tap(find.text('Ich bin dabei'));
    // Einen Frame pumpen damit die Navigation startet
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Nach Navigation: Onboarding nicht mehr sichtbar
    expect(find.text('Ich bin dabei'), findsNothing);
  });

  testWidgets('GUARDRAILS D3/D4: nennt offen, was das Gerät verlässt',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    // Seit #17 rechnet das Gerät die Route; Start und Ziel bleiben dort.
    expect(find.textContaining('rechnet dein Gerät'), findsOneWidget);
    expect(find.textContaining('Routing-Server'), findsNothing);
    // Was trotzdem rausgeht, bleibt benannt.
    expect(find.textContaining('Kachelserver'), findsOneWidget);
    expect(find.textContaining('GitHub'), findsOneWidget);
    expect(find.textContaining('warnung.bund.de'), findsOneWidget);
  });

  testWidgets('passt auch auf ein kleines Display ohne Überlauf',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Ich bin dabei'), 100);
    expect(find.text('Ich bin dabei'), findsOneWidget);
  });
}
