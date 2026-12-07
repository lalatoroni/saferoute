# SafeRoute – Welche Daten das Gerät verlassen

Stand: 07.12.2026 (Phase 1, On-Device-Routing im Aufbau, #17). Gehört zu GUARDRAILS **D2–D4**.

SafeRoute hat kein Konto, keine Telemetrie und keine Werbe- oder Analyse-SDKs (CI-Prüfung `tool/check_dependencies.py`). Netzwerkzugriffe sind nur zu einer festen Liste von Servern erlaubt (`lib/core/network/network_policy.dart`). Solange der Routing-Server noch als Rückfall dient, müssen trotzdem Daten das Gerät verlassen. Diese Seite sagt genau, welche.

## Datenflüsse

| Empfänger | Wann | Was wird gesendet | Was der Betreiber daraus erfährt |
|---|---|---|---|
| `warnung.bund.de` (BBK) | App-Start, alle 15 Min. im Hintergrund (Android) | Abruf der Warnlisten aller 6 Feeds und der Polygone je Warnung. **Kein Standort.** Alle Nutzer laden dieselben Dateien. | IP-Adresse, Zeitpunkt, dass SafeRoute genutzt wird |
| Routing-Server (`VALHALLA_BASE_URL`) | Routenberechnung, Zielwechsel | **Genaue GPS-Position (Start)**, Ziel-Grenzübergang, Polygone der schweren Gefahrenzonen | IP-Adresse + genauer Standort + gewählter Grenzübergang, also: wer wann wohin will |
| GitHub (`github.com`, Weiterleitung zu `release-assets.githubusercontent.com` bzw. `objects.githubusercontent.com`) | Nur nach Tippen auf „Offline-Routing einrichten“: Paketliste beim Öffnen, Paket erst nach Tippen auf „Laden“ | Abruf von `manifest.json` und des Routing-Pakets. **Kein Standort.** Das Basispaket ist für alle Nutzer gleich. | IP-Adresse, Zeitpunkt, dass SafeRoute genutzt wird. Beim optionalen Detailpaket zusätzlich das gewählte Land |
| Kachelserver (`TILE_URL`) | Betrachten der Karte; „Offline sichern" | Kachel-Koordinaten `z/x/y`, User-Agent `SafeRoute/1.0` | IP-Adresse + betrachteter Kartenausschnitt (bei Zoom 14 auf ca. 2 km genau); beim Offline-Sichern der ganze Routenkorridor |

Mit installiertem Routing-Paket rechnet die App auf dem Gerät und fragt den Routing-Server nur noch, wenn das Paket keine Route findet. Der Routing-Server ist der **sensibelste Punkt** der App: Er sieht genau das, was SafeRoute sonst nie wissen will. Das war im Onboarding bisher falsch beschrieben („Deine Route (kein Upload)").

## Was das für den Betrieb heißt (GUARDRAILS D3)

Vor einem Release mit fremden Nutzern:

1. **Betreiber benennen.** Wer den Routing-Server betreibt, steht in Datenschutzerklärung und App.
2. **Keine Zugriffsprotokolle mit Koordinaten.** Reverse-Proxy (z. B. nginx/Caddy) ohne Access-Log oder nur mit gekürzter IP; Valhalla selbst nicht im Debug-Logging betreiben.
3. **Nur HTTPS.** Erzwingt die App bereits (Klartext nur zu lokalen Entwicklungsservern).
4. **Entschieden (Dezember 2026): Die Startposition wird nicht gerundet.** Im Notfall zählt eine genaue und schnelle Evakuierung; eine verschobene Startposition kann die erste Abbiegung falsch machen. Der Schutz liegt deshalb beim Betrieb des Servers (Punkte 1–3), langfristig beim On-Device-Routing (Phase 2), das gar nichts mehr sendet.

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
