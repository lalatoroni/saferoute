# Goal: On-Device-Routing fertigstellen (#17)

Stand: 07.12.2026 — **erledigt.** Gemergt über #20 und #28 (enthält #23–#26), Issue #17 geschlossen. Offen: Test auf echten Geräten (siehe Aufgabenliste).

## Ziel
SafeRoute berechnet Routen **komplett auf dem Gerät**. Kein Routing-Server mehr,
Start und Ziel verlassen das Gerät nie (GUARDRAILS D3).

## Fertig, wenn
1. PR #20 (Paket-Workflow, Schritt 2a) ist grün und bereit zum Merge.
2. **Basispaket (Schritt 2b):** Die App liest `routing-aktuell/manifest.json`, lädt das
   Hauptstraßen-Paket erst **nach ausdrücklicher Freigabe** des Nutzers, prüft jede Datei
   per SHA-256, kann abgebrochene Downloads fortsetzen und zeigt das Paketdatum.
   Valhalla (`valhalla-mobile`) routet damit offline als `RouteEngine`.
3. **Erste Meile (Schritt 3):** Von der Position zum nächsten Hauptstraßenpunkt nur
   gestrichelte Luftlinie mit Hinweis „Kein Weg – nur Richtung zur nächsten Hauptstraße“ (A10).
   Einstiegspunkt liegt außerhalb aktiver Severe/Extreme-Zonen; kreuzt die Luftlinie eine
   solche Zone, warnt die App sichtbar (A11).
4. **Detailpaket (Schritt 4):** optional, pro Land, nur auf Nutzerwunsch, mit Größenangabe,
   Bestätigung, Fortsetzen nach Abbruch, löschbar. Nie automatisch.
5. Der alte `RoutingService` (Server) ist entfernt, VALHALLA_BASE_URL wird nicht mehr gebraucht.
6. Download-Host steht in der Allowlist (D2) und in `docs/privacy.md`; ODbL-Hinweis sichtbar.
7. A10/A11 in `GUARDRAILS.md` mit Tests verknüpft; README, CHANGELOG und Aufgabenliste aktuell.
8. `flutter analyze` ohne Befund, alle Tests grün, CI grün.

## Spielregeln
- Ein Schritt = ein Branch = ein Pull Request. Nicht selbst mergen.
- #17 frühestens am **13.12.2026** mergen (7-Tage-Regel E4).
- GUARDRAILS gelten immer, besonders A3 (nie still ohne Sperren routen), B1 (keine KI
  im Routing), D2 (nur Allowlist-Hosts), E7 (keine GPL-Abhängigkeiten).
- Kein Server-Fallback, keine neuen Features außerhalb von #17.
- Flutter 3.44.9 wie in der CI.

## Anhalten und den Maintainer fragen, wenn
- eine Entscheidung nötig ist, die nicht in #17 oder GUARDRAILS steht,
- `valhalla-mobile` auf iOS oder Android nicht baut oder nicht routet,
- Paketgrößen deutlich von #13 abweichen (Basis DE ≈ 94 MB gepackt),
- ein Test nur durch Abschwächen einer Regel grün würde.

## Nicht Teil dieses Goals
Verhaltenstest mit 10 Personen, Tile-Server, Disclaimer, Recht/DSFA, Material-Migration,
KI (Gemma), iOS-Hintergrund-Sync, fehlende AT/CH-Grenzübergänge.
