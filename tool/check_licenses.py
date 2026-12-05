#!/usr/bin/env python3
"""GUARDRAILS E7: Keine Copyleft-Lizenzen in den Abhängigkeiten.

SafeRoute ist MIT-lizenziert. Ein GPL-Paket (wie flutter_map_tile_caching)
würde die ganze App unter GPL stellen. Das Skript prüft nach `flutter pub get`
die LICENSE-Datei jedes gehosteten Pakets aus pubspec.lock im Pub-Cache.

Exit 1 bei GPL/AGPL/LGPL/SSPL/EUPL oder wenn ein Paket nicht im Cache liegt.
Ausnahmen nur per Pull Request mit Begründung in ALLOW.
"""
import os
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

COPYLEFT = [
    ("AGPL", re.compile(r"GNU AFFERO GENERAL PUBLIC LICENSE", re.I)),
    ("LGPL", re.compile(r"GNU LESSER GENERAL PUBLIC LICENSE", re.I)),
    ("GPL", re.compile(r"GNU GENERAL PUBLIC LICENSE", re.I)),
    ("SSPL", re.compile(r"SERVER SIDE PUBLIC LICENSE", re.I)),
    ("EUPL", re.compile(r"EUROPEAN UNION PUBLIC LICEN[CS]E", re.I)),
]
PERMISSIVE = [
    ("Apache-2.0", re.compile(r"Apache License", re.I)),
    ("MIT", re.compile(r"Permission is hereby granted, free of charge", re.I)),
    ("BSD", re.compile(r"Redistribution and use in source and binary forms", re.I)),
    ("MPL-2.0", re.compile(r"Mozilla Public License", re.I)),
    ("Zlib", re.compile(r"altered source versions must be plainly marked", re.I)),
    ("Unlicense", re.compile(r"This is free and unencumbered software", re.I)),
]

# Paketname -> Begründung (bewusst freigegebene Ausnahmen)
ALLOW = {}


def hosted_packages(lock_text):
    """(name, version) aller Pakete mit `source: hosted`."""
    result = []
    for block in re.split(r"\n(?=  [a-z0-9_]+:\n)", lock_text):
        name = re.match(r"\s*([a-z0-9_]+):\n", block)
        if not name or "source: hosted" not in block:
            continue
        version = re.search(r'^    version: "([^"]+)"', block, re.M)
        if version:
            result.append((name.group(1), version.group(1)))
    return result


def classify(text):
    for label, pattern in COPYLEFT:
        if pattern.search(text):
            # Dual-Lizenz mit einer freizügigen Alternative ist erlaubt.
            alternatives = [l for l, p in PERMISSIVE if p.search(text)]
            return (label + " (dual: " + "/".join(alternatives) + ")"
                    if alternatives else label), not alternatives
    for label, pattern in PERMISSIVE:
        if pattern.search(text):
            return label, False
    return "unbekannt", False


def main(lock_path=None, cache=None):
    lock_path = Path(lock_path or ROOT / "pubspec.lock")
    cache = Path(cache or os.environ.get("PUB_CACHE") or Path.home() / ".pub-cache")
    hosted_dir = cache / "hosted" / "pub.dev"
    packages = hosted_packages(lock_path.read_text())
    if not packages:
        print("pubspec.lock enthält keine gehosteten Pakete – Format geändert?")
        return 1

    blocked, missing, unknown, counts = [], [], [], Counter()
    for name, version in packages:
        pkg_dir = hosted_dir / f"{name}-{version}"
        files = sorted(pkg_dir.glob("LICENSE*")) + sorted(pkg_dir.glob("COPYING*"))
        if not pkg_dir.is_dir():
            missing.append(f"{name} {version}")
            continue
        text = "\n".join(f.read_text(errors="replace") for f in files)
        label, is_blocked = classify(text) if text else ("unbekannt", False)
        counts[label.split(" ")[0]] += 1
        if is_blocked and name not in ALLOW:
            blocked.append(f"{name} {version}: {label}")
        elif label == "unbekannt":
            unknown.append(f"{name} {version}")

    print(f"{len(packages)} Pakete geprüft: " +
          ", ".join(f"{k} {v}" for k, v in counts.most_common()))
    if unknown:
        print("Hinweis – Lizenz nicht erkannt, bitte manuell prüfen:")
        for entry in unknown:
            print(f"  - {entry}")
    if missing:
        print("Nicht im Pub-Cache (erst `flutter pub get` ausführen):")
        for entry in missing:
            print(f"  - {entry}")
    if blocked:
        print("Copyleft-Lizenz gefunden (GUARDRAILS E7):")
        for entry in blocked:
            print(f"  - {entry}")
    return 1 if (blocked or missing) else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
