/// Manifest der Offline-Routing-Pakete (Issue #17).
///
/// Erzeugt vom Workflow `.github/workflows/routing-packages.yml` mit
/// `tool/routing_manifest.py`. Die App liest es von einer festen Adresse und
/// lädt danach nur die Dateien, die hier mit Größe und SHA-256 stehen.
///
/// Alles, was nicht exakt passt, wird abgelehnt: Ein falsches Paket wäre
/// schlimmer als keins.
library;

/// Valhalla-Version, deren Kachelformat die App versteht
/// (`valhalla-mobile` 0.6.6 in `android/app/build.gradle.kts`).
const appValhallaVersion = '3.9.2';

/// Feste Adresse des Manifests: Vorab-Release `routing-aktuell`.
const defaultManifestUrl = String.fromEnvironment(
  'ROUTING_MANIFEST_URL',
  defaultValue: 'https://github.com/lalatoroni/saferoute/releases/download/'
      'routing-aktuell/manifest.json',
);

enum PackageKind { basis, detail }

class PackagePart {
  final String file;
  final int size;
  final String sha256;

  const PackagePart({
    required this.file,
    required this.size,
    required this.sha256,
  });
}

class RoutingPackage {
  final String name;
  final PackageKind kind;
  final List<String> countries;

  /// Stand der OSM-Daten, JJJJ-MM-TT. Wird in der App angezeigt: Das Paket
  /// kennt keine Sperrungen, die danach entstanden sind.
  final DateTime osmDate;

  /// Größe des gepackten Downloads in Bytes.
  final int size;

  /// Belegter Speicher nach dem Entpacken in Bytes.
  final int unpackedSize;

  final String sha256;
  final List<PackagePart> parts;

  const RoutingPackage({
    required this.name,
    required this.kind,
    required this.countries,
    required this.osmDate,
    required this.size,
    required this.unpackedSize,
    required this.sha256,
    required this.parts,
  });
}

class RoutingManifest {
  final String release;
  final Uri baseUrl;
  final String valhallaVersion;
  final List<RoutingPackage> packages;

  const RoutingManifest({
    required this.release,
    required this.baseUrl,
    required this.valhallaVersion,
    required this.packages,
  });

  RoutingPackage get basis =>
      packages.firstWhere((p) => p.kind == PackageKind.basis);

  List<RoutingPackage> get details =>
      packages.where((p) => p.kind == PackageKind.detail).toList();

  Uri urlOf(PackagePart part) => baseUrl.resolve(part.file);

  /// Liest und prüft ein Manifest. Wirft [FormatException] mit deutscher
  /// Begründung, wenn etwas nicht stimmt.
  static RoutingManifest parse(Object? json) {
    if (json is! Map) throw const FormatException('Manifest ist kein Objekt');
    if (json['schema'] != 1) {
      throw const FormatException('Unbekannte Manifest-Version');
    }
    final valhalla = json['valhalla'];
    if (valhalla != appValhallaVersion) {
      // Fremdes Kachelformat würde Valhalla auf dem Gerät abstürzen lassen
      // oder falsch routen.
      throw FormatException(
          'Pakete für Valhalla $valhalla, die App braucht $appValhallaVersion');
    }
    final base = Uri.tryParse(_string(json, 'base_url'));
    if (base == null || base.scheme != 'https' || !base.path.endsWith('/')) {
      throw const FormatException('base_url muss https sein und auf / enden');
    }
    final release = _string(json, 'release');
    final raw = json['packages'];
    if (raw is! List || raw.isEmpty) {
      throw const FormatException('Keine Pakete');
    }
    final packages = raw.map(_package).toList();
    if (packages.where((p) => p.kind == PackageKind.basis).length != 1) {
      throw const FormatException('Genau ein Basispaket erwartet');
    }
    final names = packages.map((p) => p.name).toSet();
    if (names.length != packages.length) {
      throw const FormatException('Paketnamen doppelt');
    }
    return RoutingManifest(
      release: release,
      baseUrl: base,
      valhallaVersion: valhalla as String,
      packages: List.unmodifiable(packages),
    );
  }

  static final _name = RegExp(r'^[a-z0-9-]+$');
  static final _file = RegExp(r'^[A-Za-z0-9._-]+$');
  static final _hash = RegExp(r'^[0-9a-f]{64}$');
  static final _date = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static const _countries = {'DE', 'AT', 'CH'};

  static RoutingPackage _package(Object? p) {
    if (p is! Map) throw const FormatException('Paket ist kein Objekt');
    final name = _string(p, 'name');
    if (!_name.hasMatch(name)) {
      throw FormatException('Ungültiger Paketname: $name');
    }
    final kind = switch (p['kind']) {
      'basis' => PackageKind.basis,
      'detail' => PackageKind.detail,
      _ => throw FormatException('$name: unbekannte Art'),
    };
    final countries = (p['countries'] as List?)?.cast<Object?>() ?? const [];
    if (countries.isEmpty ||
        !countries.every((c) => c is String && _countries.contains(c))) {
      throw FormatException('$name: Länder ungültig');
    }
    final date = _string(p, 'osm_date');
    final osmDate = _date.hasMatch(date) ? DateTime.tryParse(date) : null;
    if (osmDate == null) throw FormatException('$name: osm_date ungültig');
    if (p['format'] != 'valhalla-tar+gzip') {
      throw FormatException('$name: unbekanntes Format');
    }
    final size = _positiveInt(p, 'size', name);
    final unpacked = _positiveInt(p, 'unpacked_size', name);
    final sha = _string(p, 'sha256');
    if (!_hash.hasMatch(sha)) throw FormatException('$name: sha256 ungültig');

    final rawParts = p['parts'];
    if (rawParts is! List || rawParts.isEmpty) {
      throw FormatException('$name: keine Teile');
    }
    final parts = rawParts.map((part) {
      if (part is! Map) throw FormatException('$name: Teil ungültig');
      final file = _string(part, 'file');
      // Kein Pfad, keine Abkürzung nach oben: Dateinamen landen auf der Platte.
      if (!_file.hasMatch(file) || file.startsWith('.')) {
        throw FormatException('$name: Dateiname ungültig');
      }
      final hash = _string(part, 'sha256');
      if (!_hash.hasMatch(hash)) {
        throw FormatException('$name: $file ohne gültige sha256');
      }
      return PackagePart(
        file: file,
        size: _positiveInt(part, 'size', name),
        sha256: hash,
      );
    }).toList();
    if (parts.fold<int>(0, (s, x) => s + x.size) != size) {
      throw FormatException('$name: Teile ergeben nicht die Gesamtgröße');
    }

    return RoutingPackage(
      name: name,
      kind: kind,
      countries: List.unmodifiable(countries.cast<String>().toList()..sort()),
      osmDate: osmDate,
      size: size,
      unpackedSize: unpacked,
      sha256: sha,
      parts: List.unmodifiable(parts),
    );
  }

  static String _string(Map m, String key) {
    final v = m[key];
    if (v is! String || v.isEmpty) throw FormatException('$key fehlt');
    return v;
  }

  static int _positiveInt(Map m, String key, String name) {
    final v = m[key];
    if (v is! int || v <= 0) throw FormatException('$name: $key ungültig');
    return v;
  }
}
