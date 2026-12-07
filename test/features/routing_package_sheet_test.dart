import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/routing/routing_manifest.dart';
import 'package:saferoute/core/routing/routing_package_installer.dart';
import 'package:saferoute/core/routing/routing_packages.dart';
import 'package:saferoute/features/map/widgets/routing_package_sheet.dart';

import '../helpers/fake_github.dart';

void main() {
  group('Detailpakete (#17, Schritt 4)', detailTests);

  late Directory tmp;
  late FakeGitHub fake;
  late RoutingPackages packages;
  late RoutingManifest manifest;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('sheet');
    final b = buildPackage();
    manifest = RoutingManifest.parse(b.manifest);
    fake = FakeGitHub(b.files);
    packages = RoutingPackages(
        RoutingPackageInstaller(root: tmp, dio: fakeGitHubDio(fake)));
  });

  tearDown(() async => tmp.delete(recursive: true));

  Future<void> pump(WidgetTester tester, {Future<RoutingManifest> Function()? load}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RoutingPackageSheet(
          packages: packages,
          loadManifest: load ?? () async => manifest,
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('zeigt Stand, Download- und Speichergröße vor dem Laden',
      (tester) async {
    await pump(tester);
    expect(find.text('Stand 01.12.2026'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
    expect(find.text('Speicherbedarf'), findsOneWidget);
    expect(find.textContaining('Laden ('), findsOneWidget);
    expect(find.textContaining('nicht deinen Standort'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
  });

  testWidgets('lädt nichts ohne ausdrückliche Freigabe', (tester) async {
    await pump(tester);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(fake.requested, isEmpty);
    expect(packages.basis, isNull);
  });

  testWidgets('Tippen auf „Laden“ installiert das Paket', (tester) async {
    await pump(tester);
    // Echte Datei- und Isolate-Arbeit braucht die echte Ereignisschleife.
    await tester.runAsync(() async {
      await tester.tap(find.textContaining('Laden ('));
      for (var i = 0; i < 100 && packages.basis == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    expect(packages.basis, isNotNull);
    expect(find.text('Aktuell'), findsOneWidget);
    expect(find.text('Löschen'), findsOneWidget);
  });

  testWidgets('Paketliste nicht erreichbar: verständlicher Fehler',
      (tester) async {
    await pump(tester,
        load: () async =>
            throw const InstallException('Paketliste nicht erreichbar'));
    expect(find.text('Paketliste nicht erreichbar'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });
}

void detailTests() {
  late Directory tmp;
  late FakeGitHub fake;
  late RoutingPackages packages;
  late RoutingManifest manifest;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('detail');
    final b = buildPackage(details: ['DE', 'AT']);
    manifest = RoutingManifest.parse(b.manifest);
    fake = FakeGitHub(b.files);
    packages = RoutingPackages(
        RoutingPackageInstaller(root: tmp, dio: fakeGitHubDio(fake)));
  });

  tearDown(() async => tmp.delete(recursive: true));

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: RoutingPackageSheet(
          packages: packages,
          loadManifest: () async => manifest,
        ),
      ),
    ));
    await tester.pump();
  }

  Finder loadButton(String country) => find.descendant(
        of: find.byType(ElevatedButton),
        matching: find.textContaining('Laden ('),
      ).at(country == 'basis' ? 0 : (country == 'AT' ? 1 : 2));

  testWidgets('listet Detailpakete je Land mit Größe, lädt nichts von selbst',
      (tester) async {
    await pump(tester);
    expect(find.text('Detailpakete (optional)'), findsOneWidget);
    expect(find.text('Detail Deutschland'), findsOneWidget);
    expect(find.text('Detail Österreich'), findsOneWidget);
    expect(find.textContaining('Laden ('), findsNWidgets(3));
    expect(fake.requested, isEmpty);
  });

  testWidgets('Detailpaket: „Nein“ in der Bestätigung lädt nichts',
      (tester) async {
    await pump(tester);
    await tester.tap(loadButton('DE'));
    await tester.pumpAndSettle();
    expect(find.textContaining('laden?'), findsOneWidget);
    expect(find.textContaining('belegt danach'), findsOneWidget);
    await tester.tap(find.text('Nein'));
    await tester.pumpAndSettle();
    expect(fake.requested, isEmpty);
    expect(packages.installed, isEmpty);
  });

  testWidgets('Detailpaket: nach „Ja, laden“ installiert und löschbar',
      (tester) async {
    await pump(tester);
    // Tippen in der echten Ereignisschleife: Die Installation nach dem
    // Dialog braucht echte Datei- und Isolate-Arbeit.
    await tester.runAsync(() => tester.tap(loadButton('DE')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Ja, laden'));
      for (var i = 0; i < 100 && packages.installed.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();

    expect(packages.installed.single.name, 'detail-de');
    expect(packages.basis, isNull, reason: 'nur das gewählte Paket');
    // Nur Dateien von detail-de geladen.
    final assets = fake.requested
        .where((u) => u.host != 'github.com')
        .map((u) => u.pathSegments.last);
    expect(assets, everyElement(startsWith('detail-de.')));

    await tester.runAsync(() async {
      await tester.tap(find.text('Löschen'));
      for (var i = 0; i < 100 && packages.installed.isNotEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
    expect(packages.installed, isEmpty);
  });
}
