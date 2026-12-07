# Changelog

Alle nennenswerten Änderungen an SafeRoute. Scope-Änderungen (GUARDRAILS E4) verweisen auf ihr Issue.

## [Unreleased]

### Sicherheit und Fehlerbehebungen
- Grenzübergänge korrigiert: 11 von 14 Punkten lagen nicht an einer deutschen Grenze. Jetzt 38 geprüfte Übergänge in alle 9 Nachbarländer (#9)
- Totalausfall aller Warnquellen wurde ohne Hinweis angezeigt (#5)
- Ein fehlerhafter Feed-Eintrag brach den Sync ab; nicht ladbare Warnpolygone verschwanden still (#7)
- Onboarding und README versprachen „kein Upload" der Route, obwohl Start und Ziel an den Routing-Server gehen (#10)

### Neu
- Routing-Server entfernt (#17, Schritt 5): Routen rechnet nur noch das Gerät, Start und Ziel verlassen es nie (D3 erledigt). Ohne Paket zeigt die App einen klaren Hinweis zum Einrichten. `VALHALLA_BASE_URL` entfällt
- Offline-Routing auch auf iOS (#17, Schritt 2c): Brücke `packages/saferoute_valhalla` über Swift Package Manager. **iOS-Mindestversion jetzt 16.4** (Vorgabe von `valhalla-mobile`, Entscheidung des Maintainers 07.12.2026). Neuer Workflow prüft echtes Routen im Android-Emulator und iOS-Simulator. Valhallas Grenzen für Sperrzonen (10 km Umfang, 100 Eckpunkte) auf 2000 km und 10 000 Eckpunkte angehoben: Sonst hätte das Gerät echte Warngebiete nie umfahren, nur gewarnt (A3)
- Optionale Detailpakete je Land (#17, Schritt 4): komplettes Straßennetz für DE, AT oder CH, nur nach Bestätigung mit Größenangabe, Fortsetzen nach Abbruch, löschbar; werden vor dem Basispaket gefragt
- Erste Meile als Luftlinie (#17, Schritt 3, GUARDRAILS A10, A11): gestrichelte Richtung zur nächsten Hauptstraße mit Hinweis „Kein Weg“; Einstieg in einer Gefahrenzone wird umgangen oder sichtbar gewarnt
- Offline-Routing mit Hauptstraßen-Paket (#17, Schritt 2b): Laden erst nach Tippen, mit Größe, Stand und Datenschutzhinweis; SHA-256-Prüfung jeder Datei, Fortsetzen nach Abbruch, löschbar. Valhalla rechnet auf dem Gerät (Android), Start und Ziel bleiben dort. Der Routing-Server dient nur noch als Rückfall
- Monatlicher CI-Workflow baut die Offline-Routing-Pakete (Hauptstraßen DACH, Detail je Land) aus OpenStreetMap und veröffentlicht sie als GitHub-Release mit geprüftem Manifest (#17)
- Routing über austauschbare Engines (`RouteEngine`, `RoutePlanner`) als Grundlage für On-Device-Routing (#17); Statusmeldung zur Umfahrung jetzt getestet (A3)
- Grenzübergänge aus Sicht von Österreich und der Schweiz (31), Land wird offline erkannt; Zielpunkte ~150 m vor der Grenze auf der Grenzstraße
- Lageanzeige: Alter der Warndaten (grün/gelb/rot), Schwelle für ausgefallene Quellen, dauerhafter Hinweis auf amtliche Anweisungen (A1, A2, A4 – #5)
- Host-Allowlist für alle Netzwerkzugriffe, keine Weiterleitungen (D2 – #6)
- Schema-Prüfung der Warn-Feeds (E6 – #7)
- Ziel wählbar mit Hinweis auf mögliche Schließungen (A9 – #9)
- `docs/privacy.md`: alle Datenflüsse (D3, D4 – #10)

### Projekt
- `GUARDRAILS.md` und priorisierte Aufgabenliste (#3)
- CI: analyze, Tests, Datenschutz-Check (D1), Lizenzprüfung (E7) (#4, #8)
- `SECURITY.md`, `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, Issue-Vorlagen (E4, E5)
