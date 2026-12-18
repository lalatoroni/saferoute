# SafeRoute – Aufgabenliste

Stand: 18.12.2026 (On-Device-Routing #17 abgeschlossen; Testplan in `docs/plans/testplan.md`; Entscheidung: kein App Store, Weitergabe nur als Quellcode auf eigene Verantwortung). Quelle: README, SafeRoute_v02.md, Design-Dokument, Commit-Historie. Regeln: siehe [GUARDRAILS.md](../../GUARDRAILS.md) (IDs in Klammern).

## P0 – Phase 1 abschließen und Sicherheit
- [x] Veraltete-Daten-Anzeige: gelb ab 30 min, rot ab 6 h (A2)
- [x] Dauerhafter Hinweis „Amtliche Anweisungen haben Vorrang" (A1)
- [x] Quellen-Schwelle für „eingeschränkt verlässlich" (A4)
- [x] Feed-Schema-Prüfung: Abweichung = Quelle ausgefallen (E6)
- [x] Zentraler HTTP-Client mit Host-Allowlist (D2)
- [x] D2-Lücke schließen: Kacheln auch ohne geöffneten Kachelspeicher über `createSafeDio()` laden
- [x] Datenschutzpunkt Routing-/Kachelserver dokumentieren, Onboarding korrigieren (D3, D4)
- [x] ~~Valhalla-Server mit HTTPS hosten, ohne Koordinaten-Logs (D3)~~ entfällt: Routen rechnet das Gerät (#17)
- [ ] On-Device-Routing auf echtem iPhone und echtem Android-Gerät testen (bisher nur Simulator/Emulator in CI) – Fälle und Geräte: [testplan.md](testplan.md)
- [x] Entscheidung: Startposition wird nicht gerundet (D3)
- [ ] Tile-Server wählen, `TILE_URL` setzen (Offline-Korridor). Recherche erledigt: App nutzt Rasterkacheln (`{z}/{x}/{y}.png`); Empfehlung eigener EU-Raster-Kachelserver, Alternativen OpenFreeMap (nur Entwicklung) und PMTiles-Umbau. Empfohlen: eigener Server, danach `TILE_URL` setzen
- [ ] Rechtlichen Disclaimer formulieren (F)
- [x] Verhaltenstest mit 10 Testnutzern planen ([testplan.md](testplan.md)) und durchführen
- [x] `flutter test` und `flutter analyze` ausführen, „44 Tests" prüfen (CI, PR #4: 44 Tests grün, analyze ohne Befund)
- [x] CI mit GitHub Actions (PR #4) mergen (E1)

## P1 – Qualität und Lücken
- [ ] `package:flutter/material.dart` → `package:material_ui` migrieren (deprecated ab Flutter 3.47), danach CI-Pin 3.44.9 anheben. Hinweis: Flutter 3.44.9 lokal unter `~/development/flutter` eingerichtet (18.12.2026): 173 Tests grün, `flutter analyze` ohne Befund
- [x] Grenzübergänge korrigiert und ausgebaut (38 geprüfte Punkte in alle 9 Nachbarländer), Ziel änderbar (A9)
- [x] Grenzübergänge aus AT/CH-Perspektive (31 Übergänge, Land offline per `CountryLocator`)
- [x] Zielpunkte auf die Grenzstraße legen (61 von 69, Rest ≤ ~1,5 km)
- [ ] Fehlende AT/CH-Übergänge ergänzen (Karawanken, Nickelsdorf, Reschen, Arnoldstein, Drasenhofen, Genf-Bardonnex u. a.) und 8 ungenaue DE-Punkte nachziehen
- [ ] iOS-Hintergrund-Sync (BGTaskScheduler)
- [x] README korrigieren („nur NINA, OSM" → 6 Quellen)
- [x] Veraltete „Nächste Schritte" in SafeRoute_v02.md aufräumen
- [ ] Sync-Latenz messen (Ziel ≤ 15 min)
- [x] D1-CI-Skript: Allowlist für Pakete, kein Analytics/Tracking (`tool/check_dependencies.py`)
- [x] Lizenzprüfung für Abhängigkeiten in CI (E7)

## P2 – Vor einem Launch
- [ ] DSFA (D7)
- [ ] Impressum, Datenschutzerklärung (F)
- [ ] Nutzungsbedingungen der Datenquellen prüfen (F)
- [x] `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, Issue-Vorlagen, CHANGELOG (E4, E5)
- [x] Meldewege nur über GitHub, keine eigene E-Mail (E5)
- [ ] CODEOWNERS und Review-Pflicht, sobald es eine zweite Person gibt (E2)
- [ ] Haltungsdokument (E8)
- [x] Store-Richtlinien prüfen – entfällt: kein App Store (Entscheidung 18.12.2026), Installation aus dem Quellcode auf eigene Verantwortung
- [ ] Nutzungsbedingungen vor Weitergabe an Dritte klären: Anfrage beim BBK (Warnmultiplikator, `nina@bbk.bund.de`), BIWAPP (gewerbliche Nutzung/Weitergabe laut AGB untersagt), Polizeimeldungen; DWD und LHP sind CC BY 4.0, OSM ODbL-Attribution

## P3 – Phase 2
- [ ] Gemma 4 E2B über `flutter_gemma` evaluieren (Speicher, Tempo, Akku, Download-Größe)
- [x] B1: Routenwahl deterministisch, KI-Scope Punkt 4 gestrichen, Architektur-Test
- [ ] Prompt-Testkatalog für B2–B4 (≥ 30 Fragen)
- [ ] Modell-Download mit SHA-256-Prüfung (B7), App funktioniert ohne Modell (B6)
- [ ] Nutzerprofil (Opt-in, verschlüsselt, D5)
- [x] On-Device-Routing: Spike mit `valhalla-mobile` ([#13](https://github.com/lalatoroni/saferoute/issues/13)), Messwerte im Issue
- [x] On-Device-Routing umsetzen ([#17](https://github.com/lalatoroni/saferoute/issues/17), gemergt 07.12.2026 auf Wunsch des Maintainers):
  - [x] 1. Routing-Schnittstelle `RouteEngine` + `RoutePlanner` (Engines in Reihenfolge, Umfahrung vor Bequemlichkeit, A3 testbar)
  - [x] 2. Hauptstraßen-Basispaket: Download, Prüfsumme, Valhalla auf dem Gerät
    - [x] 2a. Pakete per CI bauen und als GitHub-Release veröffentlichen (`routing-packages.yml`, monatlich; PR #20)
    - [x] 2b. App: Manifest, Download mit Freigabe, SHA-256, Fortsetzen, Engine auf dem Gerät (Android)
    - [x] 2c. iOS-Brücke für `valhalla-mobile` (iOS ab 16.4, Entscheidung 07.12.2026)
    - [x] 5. Routing-Server entfernen, sobald Android und iOS auf dem Gerät routen (Entscheidung 07.12.2026: erst nach 2c)
  - [x] 3. Erste Meile als Luftlinie (A10, A11)
  - [x] 4. Optionales Detailpaket (nur auf Nutzerwunsch)
- [ ] Voller DACH-Kartendownload
- [ ] GDACS als Quelle

## P4 – Später, mit Gate
- [ ] C2: Red-Team-Kriterien festlegen (`docs/redteam.md`)
- [ ] Phase 3a: Social-Layer nur als Anzeige (C1–C4)
- [ ] Phase 3b: Routing-Einfluss erst nach bestandenem Gate
- [ ] Phase 4: Veröffentlichung als Quellcode-Release (kein Store), Mehrsprachigkeit, Barrierefreiheit, Feedback-Schleife
- [ ] Offene Entscheidungen: X-API-Kosten, Familien-Tracking, Schilder-Übersetzung, Crowdsourced-Sperrzonen
