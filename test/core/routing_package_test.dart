import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/network/network_policy.dart';
import 'package:saferoute/core/routing/routing_manifest.dart';
import 'package:saferoute/core/routing/routing_package_installer.dart';

import '../helpers/fake_github.dart';

Map<String, Object?> _copy(Map<String, Object?> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, Object?>;

void main() {
  group('RoutingManifest', () {
    test('liest ein gültiges Manifest', () {
      final m = RoutingManifest.parse(buildPackage().manifest);
      expect(m.basis.name, 'basis-dach');
      expect(m.basis.countries, ['AT', 'CH', 'DE']);
      expect(m.basis.osmDate, DateTime(2026, 12, 1));
      expect(m.basis.unpackedSize, 3000);
      expect(m.details, isEmpty);
      expect(m.urlOf(m.basis.parts.first).toString(),
          endsWith('/routing-20261202-0317/basis-dach.tar.gz.part00'));
    });

    void rejects(String why, void Function(Map<String, Object?> m) change) {
      test('lehnt ab: $why', () {
        final m = _copy(buildPackage().manifest);
        change(m);
        expect(() => RoutingManifest.parse(m), throwsFormatException);
      });
    }

    Map<String, Object?> pkg(Map<String, Object?> m) =>
        (m['packages'] as List).first as Map<String, Object?>;

    rejects('fremde Valhalla-Version', (m) => m['valhalla'] = '3.5.0');
    rejects('http statt https', (m) => m['base_url'] = 'http://github.com/x/');
    rejects('unbekannte Schema-Version', (m) => m['schema'] = 2);
    rejects('kein Basispaket', (m) => pkg(m)['kind'] = 'detail');
    rejects('zwei Basispakete', (m) {
      final second = _copy(pkg(m))..['name'] = 'basis-zwei';
      (m['packages'] as List).add(second);
    });
    rejects('Land außerhalb DACH', (m) => pkg(m)['countries'] = ['FR']);
    rejects('Teile passen nicht zur Größe', (m) => pkg(m)['size'] = 1);
    rejects('ungültige Prüfsumme', (m) => pkg(m)['sha256'] = 'abc');
    rejects('fehlende entpackte Größe', (m) => pkg(m).remove('unpacked_size'));
    rejects('Pfad im Dateinamen', (m) {
      ((pkg(m)['parts'] as List).first as Map)['file'] = '../evil';
    });
    rejects('ungültiges Datum', (m) => pkg(m)['osm_date'] = '1.12.2026');
  });

  group('RoutingPackageInstaller', () {
    late Directory tmp;

    setUp(() async => tmp = await Directory.systemTemp.createTemp('pkg'));
    tearDown(() async => tmp.delete(recursive: true));

    RoutingPackageInstaller installer(FakeGitHub fake) {
      return RoutingPackageInstaller(root: tmp, dio: fakeGitHubDio(fake));
    }

    test('lädt, prüft und entpackt das Paket', () async {
      final b = buildPackage();
      final fake = FakeGitHub(b.files);
      final inst = installer(fake);
      final m = RoutingManifest.parse(b.manifest);

      final phases = await inst.install(m, m.basis).map((p) => p.phase).toList();

      expect(phases.last, InstallPhase.done);
      expect(phases, contains(InstallPhase.unpack));
      final got = await inst.installed('basis-dach');
      expect(got, isNotNull);
      expect(await got!.tiles.readAsBytes(), b.tar);
      expect(got.osmDate, DateTime(2026, 12, 1));
      expect(got.release, 'routing-20261202-0317');
      expect(got.isCurrent(m.basis), isTrue);
      // Downloads werden nach dem Entpacken aufgeräumt.
      expect(Directory('${tmp.path}/basis-dach/download').existsSync(), isFalse);
    });

    test('folgt der Weiterleitung nur zu erlaubten Hosts (D2)', () async {
      final b = buildPackage();
      final fake = FakeGitHub(b.files)..redirectHost = 'evil.example.com';
      final inst = installer(fake);
      final m = RoutingManifest.parse(b.manifest);

      await expectLater(inst.install(m, m.basis).drain<void>(),
          throwsA(isA<InstallException>()));
      expect(fake.requested.map((u) => u.host), isNot(contains('evil.example.com')));
      expect(await inst.installed('basis-dach'), isNull);
    });

    test('setzt einen abgebrochenen Download fort (Range)', () async {
      final b = buildPackage(partSize: 5000); // ein Teil
      final fake = FakeGitHub(b.files)..cutAfter = 100;
      final inst = installer(fake);
      final m = RoutingManifest.parse(b.manifest);

      await expectLater(inst.install(m, m.basis).drain<void>(),
          throwsA(isA<InstallException>()));
      expect(await inst.installed('basis-dach'), isNull);

      await inst.install(m, m.basis).drain<void>();
      expect(fake.ranges.last, 'bytes=100-');
      expect(await (await inst.installed('basis-dach'))!.tiles.readAsBytes(),
          b.tar);
    });

    test('beginnt von vorn, wenn der Server nicht fortsetzen kann', () async {
      final b = buildPackage(partSize: 5000);
      final fake = FakeGitHub(b.files)
        ..cutAfter = 100
        ..supportsRange = false;
      final inst = installer(fake);
      final m = RoutingManifest.parse(b.manifest);

      await expectLater(inst.install(m, m.basis).drain<void>(),
          throwsA(isA<InstallException>()));
      await inst.install(m, m.basis).drain<void>();
      expect(await (await inst.installed('basis-dach'))!.tiles.readAsBytes(),
          b.tar);
    });

    test('lehnt manipulierte Teile ab und installiert nichts', () async {
      final b = buildPackage();
      final files = Map.of(b.files);
      final first = files.keys.first;
      files[first] = [...files[first]!]..[10] ^= 0xff;
      final inst = installer(FakeGitHub(files));
      final m = RoutingManifest.parse(b.manifest);

      await expectLater(
        inst.install(m, m.basis).drain<void>(),
        throwsA(isA<InstallException>()
            .having((e) => e.message, 'message', contains('Prüfsumme'))),
      );
      expect(await inst.installed('basis-dach'), isNull);
      expect(await inst.installedPackages(), isEmpty);
    });

    test('bereits geprüfte Teile werden nicht erneut geladen', () async {
      final b = buildPackage();
      final files = Map.of(b.files);
      final last = files.keys.last;
      final good = files[last]!;
      files[last] = [...good]..[0] ^= 0xff;
      final fake = FakeGitHub(files);
      final inst = installer(fake);
      final m = RoutingManifest.parse(b.manifest);

      await expectLater(inst.install(m, m.basis).drain<void>(),
          throwsA(isA<InstallException>()));
      files[last] = good;
      fake.requested.clear();
      await inst.install(m, m.basis).drain<void>();

      final assets = fake.requested
          .where((u) => u.host != 'github.com')
          .map((u) => u.pathSegments.last);
      expect(assets, [last]);
    });

    test('löscht ein Paket vollständig', () async {
      final b = buildPackage();
      final inst = installer(FakeGitHub(b.files));
      final m = RoutingManifest.parse(b.manifest);
      await inst.install(m, m.basis).drain<void>();

      await inst.remove('basis-dach');
      expect(await inst.installedPackages(), isEmpty);
      expect(Directory('${tmp.path}/basis-dach').existsSync(), isFalse);
    });

    test('fetchManifest liest über die Weiterleitung', () async {
      final b = buildPackage();
      final files = {
        'manifest.json': utf8.encode(jsonEncode(b.manifest)),
      };
      final inst = installer(FakeGitHub(files));
      final m = await inst.fetchManifest(Uri.parse(
          'https://github.com/lalatoroni/saferoute/releases/download/routing-aktuell/manifest.json'));
      expect(m.release, 'routing-20261202-0317');
    });

    test('fetchManifest meldet ein ungültiges Manifest verständlich', () async {
      final b = _copy(buildPackage().manifest)..['valhalla'] = '9.9.9';
      final inst = installer(FakeGitHub({
        'manifest.json': utf8.encode(jsonEncode(b)),
      }));
      await expectLater(
        inst.fetchManifest(Uri.parse('https://github.com/x/manifest.json')),
        throwsA(isA<InstallException>()
            .having((e) => e.message, 'message', contains('Valhalla'))),
      );
    });
  });

  test('App-Allowlist enthält Manifest- und Asset-Hosts (D2)', () {
    final policy = NetworkPolicy.app();
    expect(policy.allows(Uri.parse(defaultManifestUrl)), isTrue);
    expect(
        policy.allows(Uri.parse(
            'https://release-assets.githubusercontent.com/github-production-release-asset/1')),
        isTrue);
  });
}
