# SafeRoute

**Krisen-Navigations-App (Phase 1 — Experiment).** SafeRoute zeigt automatisch die Route zur nächsten Grenze und umfährt dabei aktive amtliche Gefahrenzonen — ohne Tracking, ohne Datenweitergabe.

> Dein Name, deine Route, irgendetwas über dich: SafeRoute weiß es nicht und will es nicht wissen.

---

## Features (Stand Phase 1)

- Automatische Erkennung des nächsten Grenzübergangs von Deutschland aus (Haversine, statische Liste)
- Routing über Valhalla (Open Source) — **schwere Gefahrenzonen werden als `exclude_polygons` umfahren**; gelingt das nicht, warnt die App sichtbar
- Gefahren-Overlay aus **sechs amtlichen Quellen** (`warnung.bund.de/api31`, BBK): MoWaS (das, was NINA anzeigt), KATWARN, BIWAPP, DWD, Länderübergreifendes Hochwasserportal, Polizeimeldungen
- Fällt eine Quelle aus, steht das sichtbar in der Kopfzeile — eine halbe Lage sieht sonst aus wie eine vollständige
- **Offline-Karte:** betrachtete Kacheln werden lokal gespeichert, der Korridor entlang der Route lässt sich vorab sichern
- Warndaten lokal gecacht (SQLite): Refresh bei jedem App-Start, letzte bekannte Lage bleibt ohne Netz sichtbar
- Background-Sync alle 15 Minuten (WorkManager, **nur Android** — iOS folgt)
- Kein Account, keine Cloud, keine Werbung

**Was Phase 1 noch nicht kann (ehrlich):**

- **Kein Offline-Paket für ganz DACH:** gesichert wird der Korridor um die berechnete Route (Zoom 8–14), nicht die gesamte Region — das wären mehrere GB
- **Offline-Sichern nur mit eigenem Kachelserver:** gegen `tile.openstreetmap.org` ist es gesperrt, weil die OSM Tile Usage Policy Bulk-Downloads verbietet
- **Kein On-Device-Routing:** braucht einen erreichbaren Valhalla-Server (Phase 2: FFI on-device)
- Grenzübergänge nur aus deutscher Perspektive (38 statische, mit OpenStreetMap geprüfte Punkte in alle neun Nachbarländer)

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
- Flutter SDK >= 3.11 (`flutter doctor`)
- Xcode (iOS) oder Android Studio (Android)
- Valhalla-Routing-Endpunkt (lokal oder gehostet)

**Lokale Valhalla-Instanz starten (Docker):**
```bash
docker run -p 8002:8002 ghcr.io/valhalla/valhalla:latest
```

**App starten:**
```bash
flutter pub get
flutter run --dart-define=VALHALLA_BASE_URL=http://localhost:8002
```

Ohne `VALHALLA_BASE_URL` wird automatisch `http://localhost:8002` verwendet — das funktioniert nur auf Desktop/Simulator. Auf echten Geräten muss eine über **HTTPS** erreichbare Instanz gesetzt werden (Android und iOS blockieren Klartext-HTTP standardmäßig).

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
│   ├── data/          # DACH-Grenzübergänge, Kachel-Mathematik, Tile-Quelle
│   ├── database/      # SQLite: Warnungen + Kachelspeicher
│   ├── models/        # DangerZone, RouteResult, WarningSource
│   └── services/      # Warnungen, Valhalla, Border, Sync, Offline-Karte
└── features/
    ├── onboarding/    # Trust-Statement Screen
    └── map/           # Karte, Compass, Offline-Sheet
```

| Schicht | Technologie |
|---|---|
| Karte | `flutter_map` + eigener Kachel-Cache (`CachedTileProvider`, SQLite-Blobs) |
| Routing | Valhalla HTTP API inkl. `exclude_polygons` für schwere Gefahrenzonen |
| Gefahren-Overlay | `warnung.bund.de/api31`: `{mowas,katwarn,biwapp,dwd,lhp,police}/mapData.json` + `warnings/{id}.geojson` |
| Lokaler Cache | SQLite via `sqflite` (Voll-Austausch pro Sync — aufgehobene Warnungen verschwinden) |
| Offline-Kacheln | Eigene Datenbankdatei `saferoute_tiles.db`, Korridor-Download entlang der Route |
| Background-Sync | `workmanager` (15 Min., nur Android) + Refresh bei App-Start |
| Grenzerkennung | Haversine, statische DACH-Grenzpunkte |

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
```

Aktueller Stand: 87 Tests (Unit + Widget), `flutter analyze` ohne Befund.

---

## Datenschutz

- Kein Konto, kein Nutzerprofil, keine Telemetrie, keine Werbe- oder Analyse-SDKs (CI-geprüft)
- Warnlage, Standort und Karten-Cache werden nur auf dem Gerät gespeichert
- Netzwerkzugriffe nur zu drei Servern (Allowlist): `warnung.bund.de` (ohne Standort), Routing-Server, Kachelserver
- **Ehrlich:** Zur Routenberechnung gehen Startposition und Ziel an den Routing-Server, und der Kachelserver sieht den betrachteten Kartenausschnitt. Details und Betriebsregeln: [`docs/privacy.md`](docs/privacy.md)

---

## Roadmap

| Feature | Phase 1 | Phase 2 |
|---|---|---|
| Routing | Valhalla HTTP API | On-device via Flutter FFI |
| Offline-Tiles | ✅ Korridor um die Route (Zoom 8–14) | Vollständiger DACH-Download |
| Amtliche Quellen | ✅ MoWaS, KATWARN, BIWAPP, DWD, Hochwasser, Polizei | GDACS (international) |
| Background-Sync iOS | — | BGTaskScheduler |
| Nutzerprofil | — | Fahrzeug, Personen, Gepäck |
| KI-Assistent | — | On-device Gemma 2B |

Detaillierte Pläne: [`docs/plans/`](docs/plans/) · Offene Aufgaben: [`docs/plans/aufgabenliste.md`](docs/plans/aufgabenliste.md) · Regeln und Leitplanken: [`GUARDRAILS.md`](GUARDRAILS.md)

---

## Lizenz

MIT License — siehe [LICENSE](LICENSE).
