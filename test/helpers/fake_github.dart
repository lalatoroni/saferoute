import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:saferoute/core/network/network_policy.dart';
import 'package:saferoute/core/routing/routing_manifest.dart';

/// Simuliert GitHub-Releases: `github.com` leitet auf den Asset-Host um,
/// der Range-Anfragen beantwortet.
class FakeGitHub implements HttpClientAdapter {
  final Map<String, List<int>> files;
  final requested = <Uri>[];
  final ranges = <String?>[];

  /// Bricht die erste Antwort auf eine Datei nach so vielen Bytes ab.
  int? cutAfter;
  bool supportsRange = true;
  String redirectHost = 'release-assets.githubusercontent.com';

  FakeGitHub(this.files);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final uri = options.uri;
    requested.add(uri);
    final name = uri.pathSegments.last;
    if (uri.host == 'github.com') {
      return ResponseBody.fromString('', 302, headers: {
        'location': ['https://$redirectHost/assets/$name?sig=x'],
      });
    }
    final data = files[name];
    if (data == null) return ResponseBody.fromString('nope', 404);
    final range = options.headers['Range'] as String?;
    ranges.add(range);
    var start = 0;
    var status = 200;
    if (range != null && supportsRange) {
      start = int.parse(range.substring(6, range.length - 1));
      if (start >= data.length) return ResponseBody.fromString('', 416);
      status = 206;
    }
    var body = data.sublist(start);
    final cut = cutAfter;
    if (cut != null && cut < body.length) {
      cutAfter = null;
      return ResponseBody(
        Stream.fromIterable([Uint8List.fromList(body.sublist(0, cut))])
            .followedBy(Stream.error(DioException(
                requestOptions: options,
                type: DioExceptionType.connectionError))),
        status,
      );
    }
    return ResponseBody(Stream.value(Uint8List.fromList(body)), status);
  }

  @override
  void close({bool force = false}) {}
}

extension<T> on Stream<T> {
  Stream<T> followedBy(Stream<T> other) async* {
    yield* this;
    yield* other;
  }
}

String shaOf(List<int> b) => sha256.convert(b).toString();

/// Baut ein Paket wie der Workflow: tar -> gzip -> Teile.
({Map<String, Object?> manifest, Map<String, List<int>> files, List<int> tar})
    buildPackage({int partSize = 400, String name = 'basis-dach'}) {
  final tar = List<int>.generate(3000, (i) => (i * 7) % 251);
  final gz = gzip.encode(tar);
  final files = <String, List<int>>{};
  final parts = <Map<String, Object?>>[];
  for (var i = 0, n = 0; i < gz.length; i += partSize, n++) {
    final chunk = gz.sublist(i, (i + partSize).clamp(0, gz.length));
    final file = '$name.tar.gz.part${n.toString().padLeft(2, '0')}';
    files[file] = chunk;
    parts.add({'file': file, 'size': chunk.length, 'sha256': shaOf(chunk)});
  }
  final manifest = <String, Object?>{
    'schema': 1,
    'release': 'routing-20261202-0317',
    'base_url':
        'https://github.com/lalatoroni/saferoute/releases/download/routing-20261202-0317/',
    'valhalla': appValhallaVersion,
    'built_at': '2026-12-02T05:00:00Z',
    'packages': [
      {
        'name': name,
        'kind': 'basis',
        'countries': ['DE', 'AT', 'CH'],
        'osm_date': '2026-12-01',
        'format': 'valhalla-tar+gzip',
        'size': gz.length,
        'unpacked_size': tar.length,
        'sha256': shaOf(gz),
        'parts': parts,
      },
    ],
  };
  return (manifest: manifest, files: files, tar: tar);
}

/// Dio wie in der App (Allowlist), aber mit [fake] statt Netz.
Dio fakeGitHubDio(FakeGitHub fake) => createSafeDio(
      policy: NetworkPolicy({'github.com', ...NetworkPolicy.releaseAssetHosts}),
    )..httpClientAdapter = fake;
