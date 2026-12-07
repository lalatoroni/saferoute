#!/usr/bin/env python3
"""Manifest der Routing-Pakete (Issue #17).

Die App lädt nach Freigabe durch den Nutzer zuerst das Manifest und dann die
dort genannten Dateien. Jede Datei wird per SHA-256 geprüft, bevor sie
benutzt wird.

  routing_manifest.py fragment <name> <art> <länder> <osm-datum> <entpackt-bytes> <tar.gz> <teile...>
      -> schreibt <name>.json (ein Paket)
  routing_manifest.py merge <release-tag> <base-url> <valhalla-version> <fragment.json...>
      -> schreibt manifest.json auf stdout
  routing_manifest.py check <manifest.json> [<ordner mit dateien>]
      -> prüft Schema (und, falls Ordner angegeben, Größe + Prüfsummen)

Nur Standardbibliothek, damit es ohne Installation in der CI läuft.
"""
import hashlib
import json
import os
import re
import sys
from datetime import datetime, timezone

SCHEMA_VERSION = 1
KINDS = ('basis', 'detail')
COUNTRIES = {'DE', 'AT', 'CH'}
# GitHub-Releases erlauben höchstens 2 GiB pro Datei.
MAX_PART_BYTES = 2 * 1024 ** 3
NAME_RE = re.compile(r'^[a-z0-9-]+$')


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def fragment(name, kind, countries, osm_date, unpacked_size, archive, parts):
    pkg = {
        'name': name,
        'kind': kind,
        'countries': sorted(countries.split(',')),
        'osm_date': osm_date,
        'format': 'valhalla-tar+gzip',
        'size': os.path.getsize(archive),
        # Größe der entpackten .tar auf dem Gerät, für die Anzeige vor dem Download.
        'unpacked_size': int(unpacked_size),
        'sha256': sha256(archive),
        'parts': [
            {'file': os.path.basename(p), 'size': os.path.getsize(p), 'sha256': sha256(p)}
            for p in parts
        ],
    }
    errors = check_package(pkg)
    if errors:
        sys.exit('\n'.join(errors))
    with open(f'{name}.json', 'w') as f:
        json.dump(pkg, f, indent=1)
    print(f'{name}: {pkg["size"] / 1e6:.0f} MB in {len(parts)} Teil(en)')


def merge(tag, base_url, valhalla, fragments):
    packages = []
    for path in fragments:
        with open(path) as f:
            packages.append(json.load(f))
    packages.sort(key=lambda p: (KINDS.index(p['kind']), p['name']))
    manifest = {
        'schema': SCHEMA_VERSION,
        'release': tag,
        'base_url': base_url.rstrip('/') + '/',
        # Kachelformat muss zur Valhalla-Version in der App passen.
        'valhalla': valhalla,
        'built_at': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
        'packages': packages,
    }
    errors = check_manifest(manifest)
    if errors:
        sys.exit('\n'.join(errors))
    json.dump(manifest, sys.stdout, indent=1, ensure_ascii=False)
    print()


def check_package(p):
    e = []
    n = p.get('name', '?')
    if not NAME_RE.match(str(p.get('name', ''))):
        e.append(f'{n}: ungültiger Name')
    if p.get('kind') not in KINDS:
        e.append(f'{n}: kind muss {KINDS} sein')
    if not p.get('countries') or not set(p['countries']) <= COUNTRIES:
        e.append(f'{n}: countries muss Teilmenge von {sorted(COUNTRIES)} sein')
    if not re.match(r'^\d{4}-\d{2}-\d{2}$', str(p.get('osm_date', ''))):
        e.append(f'{n}: osm_date muss JJJJ-MM-TT sein')
    if not re.match(r'^[0-9a-f]{64}$', str(p.get('sha256', ''))):
        e.append(f'{n}: sha256 fehlt')
    parts = p.get('parts') or []
    if not parts:
        e.append(f'{n}: keine Teile')
    for part in parts:
        if part.get('size', 0) > MAX_PART_BYTES:
            e.append(f'{n}: {part.get("file")} größer als 2 GiB')
        if not re.match(r'^[0-9a-f]{64}$', str(part.get('sha256', ''))):
            e.append(f'{n}: {part.get("file")} ohne sha256')
    if not isinstance(p.get('unpacked_size'), int) or p['unpacked_size'] <= 0:
        e.append(f'{n}: unpacked_size fehlt')
    if parts and sum(x.get('size', 0) for x in parts) != p.get('size'):
        e.append(f'{n}: Teile ergeben nicht die Gesamtgröße')
    return e


def check_manifest(m, folder=None):
    e = []
    if m.get('schema') != SCHEMA_VERSION:
        e.append(f'schema muss {SCHEMA_VERSION} sein')
    if not re.match(r'^\d+\.\d+\.\d+$', str(m.get('valhalla', ''))):
        e.append('valhalla-Version fehlt')
    if not str(m.get('base_url', '')).startswith('https://'):
        e.append('base_url muss https sein')
    pkgs = m.get('packages') or []
    basis = [p for p in pkgs if p.get('kind') == 'basis']
    if len(basis) != 1:
        e.append(f'genau ein Basispaket erwartet, gefunden: {len(basis)}')
    names = [p.get('name') for p in pkgs]
    if len(names) != len(set(names)):
        e.append('Paketnamen doppelt')
    for p in pkgs:
        e += check_package(p)
        if folder:
            for part in p.get('parts', []):
                path = os.path.join(folder, part['file'])
                if not os.path.exists(path):
                    e.append(f'{part["file"]} fehlt')
                elif sha256(path) != part['sha256']:
                    e.append(f'{part["file"]}: Prüfsumme falsch')
    return e


def main(argv):
    if len(argv) >= 9 and argv[1] == 'fragment':
        fragment(argv[2], argv[3], argv[4], argv[5], argv[6], argv[7], argv[8:])
    elif len(argv) >= 6 and argv[1] == 'merge':
        merge(argv[2], argv[3], argv[4], argv[5:])
    elif len(argv) in (3, 4) and argv[1] == 'check':
        with open(argv[2]) as f:
            errors = check_manifest(json.load(f), argv[3] if len(argv) == 4 else None)
        if errors:
            sys.exit('\n'.join(errors))
        print('Manifest ok')
    else:
        sys.exit(__doc__)


if __name__ == '__main__':
    main(sys.argv)
