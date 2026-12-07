import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/network/network_policy.dart';
import 'package:saferoute/core/services/offline_map_service.dart';

/// Antwortet lokal, ohne echtes Netz — und zählt, ob überhaupt gesendet wurde.
class _RecordingAdapter implements HttpClientAdapter {
  final requested = <Uri>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requested.add(options.uri);
    return ResponseBody.fromString('[]', 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  final policy = NetworkPolicy({
    NetworkPolicy.warningHost,
    'valhalla.example.org',
    'localhost',
  });

  group('GUARDRAILS D2 – NetworkPolicy', () {
    test('erlaubt den Warn-Aggregator über HTTPS', () {
      expect(
        policy.allows(Uri.parse('https://warnung.bund.de/api31/mowas/mapData.json')),
        isTrue,
      );
    });

    test('blockiert nicht gelistete Hosts', () {
      expect(policy.allows(Uri.parse('https://tracker.example.com/collect')),
          isFalse);
      expect(policy.allows(Uri.parse('https://evil.warnung.bund.de.example/')),
          isFalse);
    });

    test('blockiert Klartext-HTTP außer zu lokalen Entwicklungsservern', () {
      expect(policy.allows(Uri.parse('http://warnung.bund.de/api31')), isFalse);
      expect(policy.allows(Uri.parse('http://localhost:8002/route')), isTrue);
    });

    test('Groß-/Kleinschreibung des Hosts spielt keine Rolle', () {
      expect(policy.allows(Uri.parse('https://Warnung.Bund.DE/api31')), isTrue);
    });

    test('liest den Host aus einer Kachel-Vorlage', () {
      expect(
        NetworkPolicy.hostOf('https://tiles.example.org/{z}/{x}/{y}.png'),
        'tiles.example.org',
      );
    });

    test('App-Allowlist: Warnungen, Kacheln, Routing-Pakete – kein Routing-Server',
        () {
      final hosts = NetworkPolicy.app().allowedHosts;
      expect(hosts, contains(NetworkPolicy.warningHost));
      expect(hosts, contains('tile.openstreetmap.org'));
      expect(hosts, contains('github.com'));
      // #17: Routen rechnet das Gerät, Start und Ziel gehen nirgends hin.
      expect(hosts, isNot(contains('localhost')));
      expect(hosts, hasLength(5));
    });
  });

  group('GUARDRAILS D2 – createSafeDio', () {
    test('blockiert fremde Hosts, bevor eine Verbindung entsteht', () async {
      final adapter = _RecordingAdapter();
      final dio = createSafeDio(policy: policy)..httpClientAdapter = adapter;

      await expectLater(
        dio.get<dynamic>('https://tracker.example.com/collect'),
        throwsA(isA<DioException>().having(
          (e) => e.error,
          'error',
          isA<BlockedHostException>(),
        )),
      );
      expect(adapter.requested, isEmpty);
    });

    test('lässt erlaubte Hosts durch', () async {
      final adapter = _RecordingAdapter();
      final dio = createSafeDio(policy: policy)..httpClientAdapter = adapter;

      final response =
          await dio.get<dynamic>('https://warnung.bund.de/api31/mowas/mapData.json');
      expect(response.statusCode, 200);
      expect(adapter.requested, hasLength(1));
    });

    test('folgt keinen Weiterleitungen', () {
      expect(createSafeDio(policy: policy).options.followRedirects, isFalse);
    });
  });

  test('GUARDRAILS D2 – kein HTTP-Client am zentralen Client vorbei', () {
    final offenders = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.endsWith('network_policy.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      if (RegExp(r'\bDio\(').hasMatch(source) ||
          source.contains("package:http/") ||
          source.contains('HttpClient(')) {
        offenders.add(file.path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'HTTP-Clients nur über createSafeDio() erzeugen');
  });

  test('GUARDRAILS D2 – Kachel-Provider ohne Speicher nutzt den geprüften Client',
      () {
    final provider = CachedTileProvider();
    expect(provider.store, isNull);
    expect(
      provider.dio.interceptors.whereType<AllowlistInterceptor>(),
      hasLength(1),
    );
  });

  test('GUARDRAILS D2 – jeder TileLayer bekommt einen eigenen tileProvider',
      () {
    final missing = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      final source = file.readAsStringSync();
      var index = source.indexOf('TileLayer(');
      while (index != -1) {
        final end = source.indexOf('),', index);
        final call = source.substring(index, end == -1 ? source.length : end);
        if (!call.contains('tileProvider:')) missing.add(file.path);
        index = source.indexOf('TileLayer(', index + 1);
      }
    }
    expect(missing, isEmpty,
        reason: 'Ohne tileProvider lädt flutter_map an der Allowlist vorbei');
  });
}
