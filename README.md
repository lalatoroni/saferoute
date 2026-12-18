# SafeRoute

[![CI](https://github.com/lalatoroni/saferoute/actions/workflows/ci.yml/badge.svg)](https://github.com/lalatoroni/saferoute/actions/workflows/ci.yml)

**Krisen-Navigations-App (Phase 1 — Experiment).** SafeRoute zeigt automatisch die Route zum nächsten Grenzübergang und umfährt dabei aktive schwere amtliche Gefahrenzonen — ohne Konto, ohne Tracking, ohne Werbung.

> Dein Name, dein Konto, deine Gewohnheiten: SafeRoute kennt sie nicht und will sie nicht kennen. Was für die Routenberechnung das Gerät verlassen muss, steht offen in [`docs/privacy.md`](docs/privacy.md).

**Die Route ist eine Hilfe, keine Garantie. Amtliche Anweisungen haben immer Vorrang.**

---

## Features (Stand Phase 1)

- **Grenzübergänge:** 69 aus OpenStreetMap abgeleitete Übergänge: 38 von Deutschland in alle neun Nachbarländer, dazu 31 aus Österreich und der Schweiz hinaus. Die App erkennt offline, in welchem der drei Länder man ist, und schlägt den nächsten Übergang (Luftlinie) aus diesem Land vor.
- **Ziel wählbar:** „Ziel ändern“ zeigt die acht nächsten Übergänge — mit dem Hinweis, dass Übergänge geschlossen oder überlastet sein können
- Routing über Valhalla (Open Source), **komplett auf dem Gerät** — **schwere Gefahrenzonen werden als `exclude_polygons` umfahren**; gelingt das nicht, warnt die App sichtbar
- **Offline-Routing (Android, iOS ab 16.4):** Nach Freigabe lädt die App ein Hauptstraßen-Paket für DE/AT/CH (SHA-256-geprüft, Stand sichtbar) und rechnet die Route auf dem Gerät. Start und Ziel verlassen das Gerät nie, einen Routing-Server gibt es nicht. Optional: Detailpaket je Land mit jeder Straße, nur nach Bestätigung. Den Weg bis zur nächsten Hauptstraße zeigt die App als gestrichelte Richtung mit Hinweis „Kein Weg“ (A10, A11)
- Gefahren-Overlay aus **sechs amtlichen Quellen** (`warnung.bund.de/api31`, BBK): MoWaS (das, was NINA anzeigt), KATWARN, BIWAPP, DWD, Länderübergreifendes Hochwasserportal, Polizeimeldungen
- **Ehrliche Lageanzeige:**
  - Alter der Warndaten als Ampel: grün unter 30 Min., gelb bis 6 Std. (mit Uhrzeit), rot darüber oder ohne Daten
  - Ausgefallene Quellen stehen in der Kopfzeile; ab 3 von 6 gilt die Route als „eingeschränkt verlässlich“
  - Feed-Antworten im falschen Format zählen als Ausfall, nie als „keine Warnungen“
- Dauerhafter Hinweis: „Folge amtlichen Anweisungen. Diese Route ist eine Hilfe, keine Garantie.“
- **Offline-Karte:** betrachtete Kacheln werden lokal gespeichert, der Korridor entlang der Route lässt sich vorab sichern
- Warndaten lokal gecacht (SQLite): Refresh bei jedem App-Start, letzte bekannte Lage bleibt ohne Netz sichtbar
- Background-Sync alle 15 Minuten (WorkManager, **nur Android** — iOS folgt)
- Kein Konto, keine Cloud, keine Werbung; Netzwerkzugriffe nur zu drei Arten von Servern (Warndaten des Bundes, Kachelserver, GitHub-Releases für Routing-Pakete)

**Was Phase 1 noch nicht kann (ehrlich):**

- **Kein Offline-Paket für ganz DACH:** gesichert wird der Korridor um die berechnete Route (Zoom 8–14), nicht die gesamte Region — das wären mehrere GB
- **Offline-Sichern nur mit eigenem Kachelserver:** gegen `tile.openstreetmap.org` ist es gesperrt, weil die OSM Tile Usage Policy Bulk-Downloads verbietet
- **Ohne Routing-Paket keine Route:** Das Hauptstraßen-Paket muss einmal geladen werden (vorher, am besten im WLAN). Ohne Paket sagt die App das und zeigt, wo man es lädt
- **Nur Hauptstraßen ohne Detailpaket:** die erste Meile ist nur eine Richtung, kein Weg (A10)
- **On-Device-Routing nur in Simulator und Emulator getestet** (CI-Workflow `on-device-routing.yml`), noch nicht auf echten Geräten
- **Grenzübergänge lückenhaft für Österreich und die Schweiz** (z. B. fehlen Karawanken, Nickelsdorf, Reschenpass). Die meisten Zielpunkte liegen ~150 m vor der Grenze auf der Grenzstraße, 8 deutsche nur auf ca. 1,5 km genau. „Nächster“ heißt Luftlinie, nicht Fahrzeit.
- **Kein Wissen über offene oder geschlossene Grenzen** — die App sagt das, statt „sicher“ zu versprechen

### Welche Warnungen sperren die Route?

Nur Warnungen mit CAP-Schweregrad `Severe` oder `Extreme` gehen als
`exclude_polygons` ins Routing. Alles darunter erscheint als Layer auf der
Karte, ohne Straßen zu sperren.

Der Grund ist praktisch: Seit DWD und Hochwasserportal angebunden sind, liegen
an einem normalen Sturmtag Warnpolygone über halb Deutschland. Würden die alle
Straßen sperren, fände Valhalla gar keine Route mehr — die App wäre genau dann
nutzlos, wenn sie gebraucht wird.

---

## Setup

**Voraussetzungen:**
- Flutter SDK **3.44.9** (wie in der CI; ab 3.47 ist `package:flutter/material.dart` veraltet, Migration steht aus)
- Xcode (iOS, **ab iOS 16.4** wegen `valhalla-mobile`) oder Android Studio (Android)
**App starten:**
```bash
flutter pub get
flutter run
```

Routen rechnet die App auf dem Gerät. Beim ersten Start „Offline-Routing einrichten“ tippen und das Hauptstraßen-Paket laden; einen Routing-Server braucht es nicht.

**Karten-Tiles:** Standardmäßig wird `tile.openstreetmap.org` verwendet. Das ist nur für Entwicklung und Experimente in Ordnung — die [OSM Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/) erlaubt keine produktive App-Nutzung. Für einen Release einen eigenen bzw. kommerziellen Tile-Server setzen:

```bash
flutter run --dart-define=TILE_URL=https://dein-tileserver.example/{z}/{x}/{y}.png
```

Die Karte zeigt die ODbL-Attribution („© OpenStreetMap-Mitwirkende") dauerhaft an.

**Offline-Karte:** Kacheln, die beim Betrachten geladen werden, landen automatisch in einem lokalen SQLite-Speicher und sind danach ohne Netz verfügbar. Über „Offline sichern" im Routenpanel lässt sich zusätzlich der komplette Korridor entlang der Route vorab herunterladen (Zoom 8–14, 8 km seitlicher Puffer). Der Puffer ist Absicht: Wer eine Abfahrt verpasst oder umgeleitet wird, steht sonst genau dann vor leeren Kacheln, wenn es darauf ankommt.

Der Massen-Download ist gesperrt, solange `TILE_URL` nicht gesetzt ist — Bulk-Downloads von den öffentlichen OSM-Servern sind ausdrücklich untersagt. Die App sagt das im Dialog, statt es still zu tun.

---

## Architektur (Phase 1)

```
lib/
├── main.dart
├── core/
│   ├── data/          # Grenzübergänge, Kachel-Mathematik, Tile-Quelle
│   ├── database/      # SQLite: Warnungen + Kachelspeicher
│   ├── models/        # DangerZone, RouteResult, WarningSource, SituationStatus
│   ├── network/       # NetworkPolicy: Host-Allowlist, createSafeDio()
│   ├── routing/       # Routing-Pakete: Manifest, Download mit SHA-256, Ablage
│   └── services/      # Warnungen, Routenplanung (Valhalla auf dem Gerät), erste Meile, Grenzen, Sync, Offline-Karte
└── features/
    ├── onboarding/    # Vertrauensvertrag: was die App weiß, was das Gerät verlässt
    └── map/           # Karte, Lageanzeige, Zielauswahl, Kompass, Offline-Sheet
packages/saferoute_valhalla/  # iOS-Brücke zu valhalla-mobile (Android: MainActivity.kt)
tool/                  # CI-Prüfskripte: Abhängigkeiten, Lizenzen, Routing-Manifest
```

**Grundsätze im Code:** Entscheidungslogik (Datenalter, Quellenschwellen, Grenzwahl) liegt in reinen Dart-Klassen mit hereingereichter Uhr und ist vollständig getestet. Über Straßen entscheidet **kein Sprachmodell** — ein Architektur-Test verhindert, dass Routing- oder Warnlogik ein KI-Paket einbindet (GUARDRAILS B1).

| Schicht | Technologie |
|---|---|
| Karte | `flutter_map` + eigener Kachel-Cache (`CachedTileProvider`, SQLite-Blobs) |
| Routing | `RoutePlanner` über austauschbare Engines: Valhalla auf dem Gerät (`valhalla-mobile`; Android über `MainActivity.kt`, iOS über `packages/saferoute_valhalla`), Detailpaket vor Basispaket; mit `exclude_polygons` für schwere Gefahrenzonen. Pakete baut die CI monatlich aus OSM (`routing-packages.yml`) |
| Netzwerk | Ein zentraler Client (`createSafeDio`) mit Host-Allowlist, nur HTTPS, keine Weiterleitungen |
| Gefahren-Overlay | `warnung.bund.de/api31`: `{mowas,katwarn,biwapp,dwd,lhp,police}/mapData.json` + `warnings/{id}.geojson` |
| Lokaler Cache | SQLite via `sqflite` (Voll-Austausch pro Sync — aufgehobene Warnungen verschwinden) |
| Offline-Kacheln | Eigene Datenbankdatei `saferoute_tiles.db`, Korridor-Download entlang der Route |
| Background-Sync | `workmanager` (15 Min., nur Android) + Refresh bei App-Start |
| Grenzerkennung | Haversine über eine statische, geprüfte Liste von Grenzübergängen; Zielauswahl der 8 nächsten |

**Warum kein `flutter_map_tile_caching`?** Das Paket kann mehr als der hier
enthaltene Cache, steht aber unter GPL-v3 und würde SafeRoute als Ganzes unter
GPL-v3 stellen. Die App ist bewusst MIT-lizenziert (siehe
[SafeRoute_v02.md §11](SafeRoute_v02.md)) — deshalb die eigene, deutlich
kleinere Implementierung.

---

## Tests

```bash
flutter test
flutter analyze
python3 tool/check_dependencies.py   # keine Tracking-/Analytics-/Werbe-SDKs
python3 tool/check_licenses.py       # keine GPL/AGPL/LGPL (nach flutter pub get)
```

Aktueller Stand: 173 Unit- und Widget-Tests (lokal mit Flutter 3.44.9 geprüft), dazu ein Integrationstest auf Android-Emulator und iOS-Simulator (`integration_test/`), `flutter analyze` ohne Befund. Die CI (GitHub Actions, Flutter 3.44.9) führt alle vier Prüfungen bei jedem Pull Request aus; ohne grüne CI ist kein Merge auf `main` möglich.

---

## Datenschutz

- Kein Konto, kein Nutzerprofil, keine Telemetrie, keine Werbe- oder Analyse-SDKs (CI-geprüft)
- Warnlage, Standort und Karten-Cache werden nur auf dem Gerät gespeichert
- Netzwerkzugriffe nur zu wenigen Servern (Allowlist): `warnung.bund.de` (ohne Standort), Kachelserver, GitHub-Releases für Routing-Pakete (ohne Standort, nur nach Freigabe)
- Start und Ziel bleiben auf dem Gerät: Valhalla rechnet die Route dort (#17)
- **Ehrlich:** Der Kachelserver sieht den betrachteten Kartenausschnitt. Details und Betriebsregeln: [`docs/privacy.md`](docs/privacy.md)

---

## Roadmap

| Feature | Phase 1 | Phase 2 |
|---|---|---|
| Routing | ✅ Auf dem Gerät (`valhalla-mobile`, [#17](https://github.com/lalatoroni/saferoute/issues/17)), Hauptstraßen + optionales Detailpaket | Test auf echten Geräten |
| Offline-Tiles | ✅ Korridor um die Route (Zoom 8–14) | Vollständiger DACH-Download |
| Amtliche Quellen | ✅ MoWaS, KATWARN, BIWAPP, DWD, Hochwasser, Polizei | GDACS (international) |
| Background-Sync iOS | — | BGTaskScheduler |
| Nutzerprofil | — | Fahrzeug, Personen, Gepäck |
| KI-Assistent | — | On-device Gemma 4 E2B, fester Scope (3 Funktionen), **ohne Einfluss auf die Routenwahl** |

Detaillierte Pläne: [`docs/plans/`](docs/plans/) · Offene Aufgaben: [`docs/plans/aufgabenliste.md`](docs/plans/aufgabenliste.md) · Regeln und Leitplanken: [`GUARDRAILS.md`](GUARDRAILS.md) · Änderungen: [`CHANGELOG.md`](CHANGELOG.md)

---

## Mitmachen

- Ablauf, Regeln und lokale Prüfungen: [`CONTRIBUTING.md`](CONTRIBUTING.md)
- Sicherheitslücken und gefährliche Fehlfunktionen **vertraulich** melden: [`SECURITY.md`](SECURITY.md)
- Neue Features und Änderungen am KI-Scope: Issue-Vorlage „Scope-Änderung“ (mindestens 7 Tage Diskussion)
- Verhaltenskodex: [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md)

---

## Lizenz

MIT License — siehe [LICENSE](LICENSE).
