# SafeRoute

**Krisen-Navigations-App (Phase 1 — Experiment).** SafeRoute zeigt automatisch die Route zur nächsten Grenze und umfährt dabei aktive amtliche Gefahrenzonen — ohne Tracking, ohne Datenweitergabe.

> Dein Name, deine Route, irgendetwas über dich: SafeRoute weiß es nicht und will es nicht wissen.

---

## Features (Stand Phase 1)

- Automatische Erkennung des nächsten Grenzübergangs von Deutschland aus (Haversine, statische Liste)
- Routing über Valhalla (Open Source) — **aktive Gefahrenzonen werden als `exclude_polygons` umfahren**; gelingt das nicht, warnt die App sichtbar
- Gefahrenzonen-Overlay via amtlicher MoWaS/NINA-API (`warnung.bund.de`, BBK)
- Warndaten lokal gecacht (SQLite): Refresh bei jedem App-Start, letzte bekannte Lage bleibt ohne Netz sichtbar
- Background-Sync alle 15 Minuten (WorkManager, **nur Android** — iOS folgt)
- Kein Account, keine Cloud, keine Werbung

**Was Phase 1 noch nicht kann (ehrlich):**

- **Keine Offline-Karten:** Tiles kommen live von OSM; ohne Netz bleibt die Karte leer (Route und Warndaten aus dem Cache funktionieren)
- **Kein On-Device-Routing:** braucht einen erreichbaren Valhalla-Server (Phase 2: FFI on-device)
- Grenzübergänge nur aus deutscher Perspektive (14 statische Punkte)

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

---

## Architektur (Phase 1)

```
lib/
├── main.dart
├── core/
│   ├── data/          # Statische DACH-Grenzübergänge
│   ├── database/      # SQLite (sqflite)
│   ├── models/        # DangerZone, RouteResult
│   └── services/      # NINA, Valhalla, Border, Sync
└── features/
    ├── onboarding/    # Trust-Statement Screen
    └── map/           # Karte + Compass Widget
```

| Schicht | Technologie |
|---|---|
| Karte | `flutter_map` + OSM-Tiles (live, kein Offline-Cache) |
| Routing | Valhalla HTTP API inkl. `exclude_polygons` für Gefahrenzonen |
| Gefahren-Overlay | MoWaS/NINA-API (`warnung.bund.de/api31`: `mowas/mapData.json` + `warnings/{id}.geojson`) |
| Lokaler Cache | SQLite via `sqflite` (Voll-Austausch pro Sync — aufgehobene Warnungen verschwinden) |
| Background-Sync | `workmanager` (15 Min., nur Android) + Refresh bei App-Start |
| Grenzerkennung | Haversine, statische DACH-Grenzpunkte |

---

## Tests

```bash
flutter test
flutter analyze
```

Aktueller Stand: 17 Tests (Unit + Widget).

---

## Datenschutz

- Kein Nutzerprofil
- Kein Upload von Standortdaten
- Keine Telemetrie
- Nur öffentliche APIs (NINA, OSM)
- Alle Daten lokal auf dem Gerät

---

## Roadmap

| Feature | Phase 1 | Phase 2 |
|---|---|---|
| Routing | Valhalla HTTP API | On-device via Flutter FFI |
| Offline-Tiles | — (OSM live) | Vollständiger DACH-Download |
| Background-Sync iOS | — | BGTaskScheduler |
| KATWARN | — | Analog zu NINA |
| KI-Assistent | — | On-device Gemma 2B |

Detaillierte Pläne: [`docs/plans/`](docs/plans/)

---

## Lizenz

MIT License — siehe [LICENSE](LICENSE).
