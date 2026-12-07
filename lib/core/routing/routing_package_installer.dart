import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../network/network_policy.dart';
import 'routing_manifest.dart';

/// Ein fertig installiertes Routing-Paket auf dem Gerät.
class InstalledPackage {
  final String name;
  final PackageKind kind;
  final List<String> countries;
  final DateTime osmDate;
  final String release;
  final String sha256;

  /// Valhalla-Kachelpaket (`.tar`), das die Engine öffnet.
  final File tiles;

  const InstalledPackage({
    required this.name,
    required this.kind,
    required this.countries,
    required this.osmDate,
    required this.release,
    required this.sha256,
    required this.tiles,
  });

  /// Ist [package] dieselbe Version wie die installierte?
  bool isCurrent(RoutingPackage package) => package.sha256 == sha256;
}

enum InstallPhase { download, verify, unpack, done }

class InstallProgress {
  final InstallPhase phase;

  /// Geladene Bytes des gepackten Downloads (inkl. bereits vorhandener Teile).
  final int received;
  final int total;

  const InstallProgress(this.phase, this.received, this.total);

  double get fraction => total == 0 ? 1 : received / total;
}

/// Ein Paket konnte nicht installiert werden. [message] ist für Menschen.
class InstallException implements Exception {
  final String message;

  const InstallException(this.message);

  @override
  String toString() => 'InstallException: $message';
}

/// Lädt Routing-Pakete nach Freigabe durch den Nutzer und legt sie ab
/// (Issue #17, Schritt 2).
///
/// - Jede Datei wird per SHA-256 geprüft, bevor sie benutzt wird.
/// - Ein abgebrochener Download macht beim nächsten Versuch weiter
///   (HTTP-Range), statt von vorn zu beginnen.
/// - Ein Paket gilt erst als installiert, wenn `package.json` geschrieben
///   ist. Das passiert als letzter Schritt, nach dem Umbenennen der Kacheln.
///
/// Der Installer startet nie von selbst. Wer ihn aufruft, muss vorher die
/// Freigabe des Nutzers eingeholt haben.
class RoutingPackageInstaller {
  /// Ablage: `<root>/<paketname>/{tiles.tar, package.json, download/}`.
  final Directory root;
  final Dio dio;

  RoutingPackageInstaller({required this.root, Dio? dio})
      : dio = dio ?? createSafeDio();

  static const _maxRedirects = 5;

  Directory _dir(String name) => Directory('${root.path}/$name');

  /// Lädt und prüft das Manifest. Wirft [InstallException].
  Future<RoutingManifest> fetchManifest([Uri? url]) async {
    try {
      final response = await _get(
        url ?? Uri.parse(defaultManifestUrl),
        responseType: ResponseType.plain,
      );
      if (response.statusCode != 200) {
        throw InstallException(
            'Paketliste nicht erreichbar (HTTP ${response.statusCode})');
      }
      return RoutingManifest.parse(jsonDecode(response.data as String));
    } on InstallException {
      rethrow;
    } on FormatException catch (e) {
      throw InstallException('Paketliste ungültig: ${e.message}');
    } on DioException catch (e) {
      throw InstallException('Paketliste nicht erreichbar: ${_reason(e)}');
    }
  }

  /// Installierte Pakete; halb fertige zählen nicht.
  Future<List<InstalledPackage>> installedPackages() async {
    if (!await root.exists()) return const [];
    final result = <InstalledPackage>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final info = await _readInfo(entity);
      if (info != null) result.add(info);
    }
    result.sort((a, b) => a.kind == b.kind
        ? a.name.compareTo(b.name)
        : a.kind.index.compareTo(b.kind.index));
    return result;
  }

  Future<InstalledPackage?> installed(String name) => _readInfo(_dir(name));

  /// Löscht ein Paket samt angefangener Downloads.
  Future<void> remove(String name) async {
    final dir = _dir(name);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Lädt [package] aus [manifest], prüft und entpackt es.
  ///
  /// Wirft [InstallException]; bereits geprüfte Teile bleiben liegen, damit
  /// der nächste Versuch dort weitermacht.
  Stream<InstallProgress> install(
    RoutingManifest manifest,
    RoutingPackage package, {
    CancelToken? cancel,
  }) async* {
    final dir = _dir(package.name);
    final download = Directory('${dir.path}/download');
    await download.create(recursive: true);

    final total = package.size;
    var before = 0;
    for (final part in package.parts) {
      final target = File('${download.path}/${part.file}');
      if (!await _isVerified(target, part)) {
        await for (final got in _downloadPart(
            manifest.urlOf(part), target, part, cancel)) {
          yield InstallProgress(InstallPhase.download, before + got, total);
        }
        yield InstallProgress(InstallPhase.verify, before + part.size, total);
        if (!await _isVerified(target, part)) {
          await target.delete();
          throw InstallException(
              'Prüfsumme von ${part.file} stimmt nicht. Bitte erneut versuchen.');
        }
      }
      before += part.size;
      yield InstallProgress(InstallPhase.download, before, total);
    }

    yield InstallProgress(InstallPhase.unpack, total, total);
    final parts = [
      for (final p in package.parts) '${download.path}/${p.file}',
    ];
    final tmp = '${dir.path}/tiles.tar.tmp';
    final String? error;
    try {
      error = await _unpackInIsolate(
          parts, tmp, package.sha256, package.unpackedSize);
    } on FileSystemException catch (e) {
      await _deleteIfExists(File(tmp));
      throw InstallException('Entpacken fehlgeschlagen: ${e.message}. '
          'Ist genug Speicher frei?');
    }
    if (error != null) {
      await _deleteIfExists(File(tmp));
      // Die Teile waren einzeln korrekt, das Ganze nicht: Manifest und Dateien
      // passen nicht zusammen. Neu laden hilft nur mit frischen Teilen.
      await download.delete(recursive: true);
      throw InstallException(error);
    }

    // Erst die Kacheln an ihren Platz, dann die Beschreibung: Ohne
    // package.json gilt das Paket als nicht installiert.
    final tiles = await File(tmp).rename('${dir.path}/tiles.tar');
    final info = File('${dir.path}/package.json');
    await info.writeAsString(jsonEncode({
      'name': package.name,
      'kind': package.kind.name,
      'countries': package.countries,
      'osm_date': _date(package.osmDate),
      'release': manifest.release,
      'sha256': package.sha256,
    }));
    await download.delete(recursive: true);
    assert(await tiles.exists());
    yield InstallProgress(InstallPhase.done, total, total);
  }

  Stream<int> _downloadPart(
    Uri url,
    File target,
    PackagePart part,
    CancelToken? cancel,
  ) async* {
    final partial = File('${target.path}.partial');
    var have = await partial.exists() ? await partial.length() : 0;
    if (have > part.size) {
      await partial.delete();
      have = 0;
    }

    if (have < part.size) {
      final Response<ResponseBody> response;
      try {
        response = await _get(
          url,
          responseType: ResponseType.stream,
          headers: have > 0 ? {'Range': 'bytes=$have-'} : null,
          cancel: cancel,
        );
      } on DioException catch (e) {
        throw InstallException('Download unterbrochen: ${_reason(e)}');
      }
      final status = response.statusCode;
      final FileMode mode;
      if (status == 206) {
        mode = FileMode.append;
      } else if (status == 200) {
        // Server kann nicht fortsetzen: von vorn.
        have = 0;
        mode = FileMode.write;
      } else if (status == 416 && have > 0) {
        // Schon alles da.
        mode = FileMode.append;
      } else {
        throw InstallException('Download fehlgeschlagen (HTTP $status)');
      }

      if (status != 416) {
        final sink = partial.openWrite(mode: mode);
        try {
          await for (final chunk in response.data!.stream) {
            have += chunk.length;
            if (have > part.size) {
              throw const InstallException('Datei größer als angekündigt');
            }
            sink.add(chunk);
            yield have;
          }
        } on DioException catch (e) {
          throw InstallException('Download unterbrochen: ${_reason(e)}');
        } finally {
          await sink.close();
        }
      }
    }

    if (have != part.size) {
      throw const InstallException(
          'Download unvollständig. Bitte erneut versuchen.');
    }
    if (await target.exists()) await target.delete();
    await partial.rename(target.path);
  }

  /// GET, der Weiterleitungen nur folgt, solange jedes Ziel die
  /// Host-Allowlist passiert (GUARDRAILS D2). GitHub leitet Release-Dateien
  /// auf einen eigenen Download-Host um.
  Future<Response<T>> _get<T>(
    Uri url, {
    required ResponseType responseType,
    Map<String, String>? headers,
    CancelToken? cancel,
  }) async {
    var current = url;
    for (var i = 0; i <= _maxRedirects; i++) {
      final response = await dio.getUri<T>(
        current,
        cancelToken: cancel,
        options: Options(
          responseType: responseType,
          headers: headers,
          followRedirects: false,
          validateStatus: (s) => s != null && s < 500,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status >= 300 && status < 400) {
        final location = response.headers.value('location');
        if (location == null) break;
        current = current.resolve(location);
        if (responseType == ResponseType.stream) {
          // Antwortkörper der Weiterleitung verwerfen.
          await (response.data as ResponseBody?)?.stream.drain<void>();
        }
        continue;
      }
      return response;
    }
    throw const InstallException('Zu viele Weiterleitungen');
  }

  Future<bool> _isVerified(File file, PackagePart part) async {
    if (!await file.exists() || await file.length() != part.size) return false;
    return await _hashInIsolate(file.path) == part.sha256;
  }

  Future<InstalledPackage?> _readInfo(Directory dir) async {
    try {
      final info = File('${dir.path}/package.json');
      final tiles = File('${dir.path}/tiles.tar');
      if (!await info.exists() || !await tiles.exists()) return null;
      final m = jsonDecode(await info.readAsString()) as Map;
      return InstalledPackage(
        name: m['name'] as String,
        kind: PackageKind.values.byName(m['kind'] as String),
        countries: (m['countries'] as List).cast<String>(),
        osmDate: DateTime.parse(m['osm_date'] as String),
        release: m['release'] as String,
        sha256: m['sha256'] as String,
        tiles: tiles,
      );
    } catch (_) {
      return null;
    }
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static String _reason(DioException e) {
    if (e.error is BlockedHostException) return 'Server nicht erlaubt';
    return switch (e.type) {
      DioExceptionType.cancel => 'abgebrochen',
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout =>
        'keine Verbindung',
      _ => 'Netzwerkfehler',
    };
  }

  static Future<void> _deleteIfExists(File f) async {
    if (await f.exists()) await f.delete();
  }
}

// Läuft in einem eigenen Isolate, damit die Oberfläche nicht hängt.
// Top-Level, damit die Closures nichts aus dem Installer (Dio) mitschleppen,
// das sich nicht an ein Isolate schicken lässt.
Future<String> _hashInIsolate(String path) =>
    Isolate.run(() => _sha256OfFiles([path]));

Future<String?> _unpackInIsolate(
        List<String> parts, String tmp, String sha, int unpacked) =>
    Isolate.run(() => _joinVerifyUnpack(parts, tmp, sha, unpacked));

// Synchron mit festen Blöcken: Der Speicherbedarf bleibt klein, egal wie
// groß das Paket ist.
const _block = 1 << 20;

void _readBlocks(String path, void Function(List<int>) onBlock) {
  final f = File(path).openSync();
  try {
    while (true) {
      final block = f.readSync(_block);
      if (block.isEmpty) break;
      onBlock(block);
    }
  } finally {
    f.closeSync();
  }
}

String _sha256OfFiles(List<String> paths) {
  final out = _DigestSink();
  final input = sha256.startChunkedConversion(out);
  for (final p in paths) {
    _readBlocks(p, input.add);
  }
  input.close();
  return out.value.toString();
}

/// Fügt die Teile zusammen, prüft die Gesamt-Prüfsumme und entpackt nach
/// [tmpPath]. Liefert eine Fehlermeldung oder `null`.
String? _joinVerifyUnpack(
  List<String> parts,
  String tmpPath,
  String expectedSha,
  int expectedUnpacked,
) {
  final hashOut = _DigestSink();
  final hash = sha256.startChunkedConversion(hashOut);
  final out = File(tmpPath).openSync(mode: FileMode.write);
  var written = 0;
  final unzip = gzip.decoder.startChunkedConversion(
    _CallbackByteSink((chunk) {
      written += chunk.length;
      out.writeFromSync(chunk);
    }),
  );

  try {
    for (final p in parts) {
      _readBlocks(p, (block) {
        hash.add(block);
        unzip.add(block);
      });
    }
    unzip.close();
  } on FormatException {
    out.closeSync();
    return 'Paket beschädigt (kein gültiges gzip)';
  } finally {
    hash.close();
  }
  out.closeSync();

  if (hashOut.value.toString() != expectedSha) {
    return 'Prüfsumme des Pakets stimmt nicht. Bitte erneut laden.';
  }
  if (written != expectedUnpacked) {
    return 'Entpackte Größe stimmt nicht mit der Paketliste überein.';
  }
  return null;
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;

  Digest get value => _value!;

  @override
  void add(Digest data) => _value = data;

  @override
  void close() {}
}

class _CallbackByteSink implements Sink<List<int>> {
  final void Function(List<int>) onChunk;

  _CallbackByteSink(this.onChunk);

  @override
  void add(List<int> chunk) => onChunk(chunk);

  @override
  void close() {}
}
