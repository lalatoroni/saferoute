import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/routing/routing_manifest.dart';
import 'package:saferoute/core/routing/routing_package_installer.dart';
import 'package:saferoute/core/routing/routing_packages.dart';
import 'package:saferoute/features/map/widgets/routing_package_sheet.dart';

import '../helpers/fake_github.dart';

void main() {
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
