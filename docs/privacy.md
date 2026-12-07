# SafeRoute – Welche Daten das Gerät verlassen

Stand: 07.12.2026 (Phase 1, Routen werden auf dem Gerät berechnet, #17). Gehört zu GUARDRAILS **D2–D4**.

SafeRoute hat kein Konto, keine Telemetrie und keine Werbe- oder Analyse-SDKs (CI-Prüfung `tool/check_dependencies.py`). Netzwerkzugriffe sind nur zu einer festen Liste von Servern erlaubt (`lib/core/network/network_policy.dart`). Routen rechnet das Gerät selbst: **Start und Ziel verlassen es nie.** Ein paar Daten gehen trotzdem raus. Diese Seite sagt genau, welche.

## Datenflüsse

| Empfänger | Wann | Was wird gesendet | Was der Betreiber daraus erfährt |
|---|---|---|---|
| `warnung.bund.de` (BBK) | App-Start, alle 15 Min. im Hintergrund (Android) | Abruf der Warnlisten aller 6 Feeds und der Polygone je Warnung. **Kein Standort.** Alle Nutzer laden dieselben Dateien. | IP-Adresse, Zeitpunkt, dass SafeRoute genutzt wird |
| GitHub (`github.com`, Weiterleitung zu `release-assets.githubusercontent.com` bzw. `objects.githubusercontent.com`) | Nur nach Tippen auf „Offline-Routing einrichten“: Paketliste beim Öffnen, Paket erst nach Tippen auf „Laden“ | Abruf von `manifest.json` und des Routing-Pakets. **Kein Standort.** Das Basispaket ist für alle Nutzer gleich. | IP-Adresse, Zeitpunkt, dass SafeRoute genutzt wird. Beim optionalen Detailpaket zusätzlich das gewählte Land |
| Kachelserver (`TILE_URL`) | Betrachten der Karte; „Offline sichern" | Kachel-Koordinaten `z/x/y`, User-Agent `SafeRoute/1.0` | IP-Adresse + betrachteter Kartenausschnitt (bei Zoom 14 auf ca. 2 km genau); beim Offline-Sichern der ganze Routenkorridor |

Einen Routing-Server gibt es nicht mehr (#17). Ohne geladenes Routing-Paket zeigt die App keine Route und sagt, wie man das Paket lädt; sie fällt nie still auf einen Server zurück.

## Start und Ziel (GUARDRAILS D3)

- Valhalla läuft in der App (`valhalla-mobile`, Android und iOS). Startposition, Ziel und Gefahrenzonen bleiben auf dem Gerät.
- Die Startposition wird nicht gerundet (Entscheidung Dezember 2026): Sie verlässt das Gerät ja nicht mehr.
- Früher gingen Start und Ziel an einen Routing-Server. Dieser Weg ist entfernt, auch als Rückfall.

## Routing-Pakete (Issue #17)

- Die App lädt nie von selbst. Freigabe: Knopf mit Größenangabe.
- Jede Datei wird per SHA-256 gegen das Manifest geprüft, bevor sie benutzt wird. Das Manifest legt auch die Valhalla-Version fest; passt sie nicht zur App, wird nichts geladen.
- Die Pakete stehen unter ODbL (© OpenStreetMap-Mitwirkende); die App nennt das im Dialog und auf der Karte.

## Kachelserver (GUARDRAILS D4)

- Der öffentliche OSM-Server ist nur für Entwicklung gedacht und für Massen-Downloads gesperrt (`TileSource`).
- Für einen Release: eigener oder vertraglich gebundener Kachelserver, ebenfalls ohne Access-Logs.
- Wer Spuren minimieren will, sichert den Korridor vorab im WLAN („Offline sichern"). Danach kommt die Karte aus dem Gerät.

## Was nicht passiert

- Keine Weitergabe an Dritte durch die App, keine Cookies, keine Werbe-IDs.
- Keine Weiterleitungen zu anderen Hosts. Einzige Ausnahme: Beim Paket-Download folgt die App GitHubs Weiterleitung, aber nur, wenn das Ziel selbst auf der Liste steht.
- Keine Speicherung von Standort oder Route außerhalb des Geräts durch die App selbst. Was die Server-Betreiber speichern, regelt deren Konfiguration (siehe oben).
