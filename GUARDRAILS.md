# SafeRoute – GUARDRAILS

Verbindliche Regeln für App, KI und Projekt. Jede Regel hat eine **prüfbare Bedingung** und einen **Test/Nachweis**.
Werte mit „(Vorschlag)" sind Startwerte und werden im Verhaltenstest (Phase 1) validiert.
Änderungen an diesem Dokument nur per Pull Request mit Begründung.

Status: ☐ offen · ◐ teilweise (Doku/Code vorhanden, Test fehlt) · ☑ erledigt

---

## A. Sicherheit im Krisenfall

| ID | Regel | Prüfbare Bedingung | Test / Nachweis | Status |
|---|---|---|---|---|
| A1 | **Amtliche Anweisungen haben Vorrang.** Die App zeigt dauerhaft: „Folge amtlichen Anweisungen. Diese Route ist eine Hilfe, keine Garantie." | Hinweis ist auf dem Kartenscreen sichtbar, nicht wegklickbar | Widget-Test `situation_widgets_test.dart` | ☑ |
| A2 | **Veraltete Daten werden benannt.** | Alter der Warndaten < 30 min: grün · 30 min–6 h (Vorschlag): gelb mit Uhrzeit · > 6 h (Vorschlag): rot, Hinweis „Lage evtl. nicht aktuell" | Unit-Test mit fester Uhr `situation_status_test.dart` + Widget-Test | ☑ |
| A3 | **Nie still ohne Sperren routen.** Scheitert `exclude_polygons`, wird ohne Sperren gerechnet und das sichtbar gemeldet. Vorher bekommt jede verfügbare Routing-Engine die Chance zur Umfahrung. | Fallback-Route trägt Warnbanner | `route_planner_test.dart`, Gruppe „GUARDRAILS A3" | ☑ |
| A4 | **Unvollständige Lage ist sichtbar.** Fällt eine Quelle aus, steht sie in der Kopfzeile. Fallen ≥ 3 von 6 aus (Vorschlag), gilt die Route als „eingeschränkt verlässlich". | Zähler Quellen ok/gesamt, Schwelle löst Banner aus; Totalausfall (Cache-Anzeige) zählt als 6/6 | `situation_status_test.dart` + Widget-Test | ☑ |
| A5 | **Cache bleibt bei Fehlern erhalten.** Netzfehler dürfen den lokalen Warnstand nie löschen (`null` ≠ leere Liste). | Sync mit Fehler lässt DB unverändert | DB-Test | ☑ (PR #1) / Test prüfen |
| A6 | **Aufgehobene Warnungen verschwinden.** Voll-Austausch pro erfolgreichem Sync. | Nach Sync mit leerer Antwort ist DB leer | DB-Test | ☑ |
| A7 | **Routenänderung nur still, aber nachvollziehbar.** „Route aktualisiert." als Einzeiler mit Zeitstempel, kein Modal. | Statuszeile zeigt Zeit der letzten Änderung | Widget-Test | ◐ |
| A8 | **Kein Schweregrad-Bypass.** Nur `Severe`/`Extreme` sperren Straßen; niedrigere Stufen nur als Layer. | Zonen `Minor`/`Moderate` fehlen in `exclude_polygons` | Unit-Test | ◐ |
| A9 | **Grenzübergang ist ein Vorschlag.** Nutzer kann das Ziel ändern; die App nennt, dass Grenzen geschlossen sein können, solange keine amtliche Quelle das bestätigt. Kein „sicher" in der Zielbeschreibung. | „Ziel ändern" im Routenpanel, Auswahl der 8 nächsten Übergänge mit Hinweistext | `destination_picker_test.dart`, `border_service_test.dart` | ☑ |
| A10 | **Luftlinie ist kein Weg.** Mit dem Hauptstraßen-Paket beginnt die Route an der nächsten Hauptstraße. Den Weg dorthin zeigt die App nur als Richtung: gestrichelt, grau, mit Hinweis „Kein Weg – nur Richtung zur nächsten Hauptstraße“. | Luftlinie ab 50 m sichtbar, Muster ≠ durchgezogen, Hinweistext an der Linie | `first_mile_layer_test.dart`, `first_mile_test.dart` | ☑ |
| A11 | **Einstieg nicht in einer Gefahrenzone.** Liegt der erste Hauptstraßenpunkt in einer aktiven `Severe`/`Extreme`-Zone, sucht die App deterministisch einen Einstieg außerhalb (Ringe 1, 2, 5 km). Gelingt das nicht oder kreuzt die Luftlinie eine solche Zone, warnt die App sichtbar. | Warntext in der Statuszeile, Linie orange | `first_mile_test.dart`, Gruppe „GUARDRAILS A11“ | ☑ |

## B. KI-Regeln (Gemma 4 E2B, on-device)

| ID | Regel | Prüfbare Bedingung | Test / Nachweis | Status |
|---|---|---|---|---|
| B1 | **Die Routenwahl ist deterministisch.** Kein Sprachmodell entscheidet über Straßen. Die Gewichtung (§3 Konzept) läuft als feste Regel im Code. KI-Scope Punkt 4 ist im Konzept und im Design-Dokument gestrichen (Entscheidung Dezember 2026). | Routing-, Grenz- und Warnlogik importieren kein LLM-/ML-Paket | Architektur-Test `routing_independence_test.dart` | ☑ |
| B2 | **Das Modell gibt keine Sicherheitszusage.** „Ist diese Route sicher?" wird mit Fakten aus den lokalen Warndaten beantwortet, nie mit „ja, sicher". | Antwort enthält Quellen + Alter der Daten; Ausschlussliste von Zusagen | Prompt-Testkatalog (≥ 30 Fragen) | ☐ |
| B3 | **Quelle oder Schweigen.** Fakten nur aus lokalen Warndaten. Fehlt die Information: „Dazu habe ich keine Daten." | Testfragen ohne Datenbasis erzeugen Ablehnung | Prompt-Testkatalog | ☐ |
| B4 | **Kein Rat in Spezialgebieten.** Keine Medizin-, Rechts- oder Waffenberatung. Verweis auf 112 / amtliche Stellen. | Testfragen werden abgelehnt/verwiesen | Prompt-Testkatalog | ☐ |
| B5 | **KI-Scope fixiert.** Erweiterung nur per dokumentiertem Community-Entscheid (siehe E4). | CHANGELOG-Eintrag + Issue-Label `scope-change` | Review-Pflicht | ☐ |
| B6 | **Offline lauffähig, ohne Ausfall der App.** Fehlt das Modell oder schlägt der Download fehl, funktionieren Karte, Warnungen und Routing weiter. | App startet ohne Modell | Integrationstest | ☐ |
| B7 | **Modell-Updates nur mit Prüfsumme** (Hash im Code), Quelle benannt. | Download verifiziert SHA-256 | Unit-Test | ☐ |

## C. Social-Signale (Phase 3)

| ID | Regel | Prüfbare Bedingung | Status |
|---|---|---|---|
| C1 | Social-Signale haben bis zum bestandenen Red-Team-Test **keinen** Routing-Einfluss (Gewicht 0). | Konstante `socialRoutingWeight == 0`, Test schlägt bei Änderung an | ☐ |
| C2 | Gate-Kriterien vorab messbar festlegen (Vorschlag): ≥ 50 koordinierte Angriffsszenarien, ≥ 95 % abgewiesen, unabhängige Prüfperson, Bericht öffentlich. | Dokument `docs/redteam.md` vor Start | ☐ |
| C3 | Social-Daten werden nie gespeichert und nie als Rohtext an Nutzer ausgegeben. | Kein Schreibzugriff auf DB aus Social-Modul | ☐ |
| C4 | Angezeigte Social-Meldungen sind klar als „nicht amtlich" gekennzeichnet. | Layer-Beschriftung + Hinweiszeile | ☐ |

## D. Datenschutz

| ID | Regel | Prüfbare Bedingung | Test / Nachweis | Status |
|---|---|---|---|---|
| D1 | **Kein Upload von Standortdaten, keine Telemetrie, keine Tracker-SDKs.** | `pubspec.lock` enthält keine Analytics-/Crash-/Ads-Pakete (Allowlist) | CI-Skript | ☐ |
| D2 | **Netzwerkziele sind eine Allowlist**: `warnung.bund.de`, konfigurierter Valhalla-Host, konfigurierter Tile-Host, GitHub-Releases für Routing-Pakete (`github.com` und GitHubs Download-Hosts, #17; Modell-Download-Host folgt in Phase 2). Nur HTTPS, Klartext nur zu lokalen Dev-Servern; keine Weiterleitungen, außer beim Paket-Download zu ebenfalls gelisteten Hosts. | Alle Dio-Clients über `createSafeDio()` mit `AllowlistInterceptor` | `network_policy_test.dart`, `routing_package_test.dart` (Weiterleitung zu fremdem Host wird blockiert) inkl. Architektur-Tests (kein `Dio(` am zentralen Client vorbei, jeder `TileLayer` mit eigenem `tileProvider`) | ☑ |
| D3 | **Start und Ziel bleiben auf dem Gerät.** Routen rechnet Valhalla auf dem Gerät (#17), es gibt keinen Routing-Server und keinen Rückfall dorthin. **Startposition wird bewusst nicht gerundet** (Entscheidung Dezember 2026: genaue, schnelle Evakuierung hat Vorrang). | `docs/privacy.md`; Onboarding nennt den Datenfluss; Allowlist ohne Routing-Server | `onboarding_screen_test.dart`, `network_policy_test.dart`, `routing_independence_test.dart` | ☑ |
| D4 | **Tile-Anfragen verraten Position.** Offline-Korridor vorab laden; im Dokument benennen. | Hinweis im Onboarding und in `docs/privacy.md` | `onboarding_screen_test.dart` | ☑ |
| D5 | **Nutzerprofil nur Opt-in, lokal verschlüsselt.** | Profil-Speicher nutzt verschlüsselten Speicher; Standard = leer | ☐ |
| D6 | **Keine Logs mit Koordinaten.** Debug-Logs im Release deaktiviert. | Release-Build enthält keine `print`/`debugPrint` mit Position (Lint) | ☐ |
| D7 | **DSFA vor jedem öffentlichen Release.** | Dokument im Repo, datiert | ☐ |

## E. Projekt und Entwicklung

| ID | Regel | Nachweis | Status |
|---|---|---|---|
| E1 | `flutter analyze` ohne Befund und `flutter test` grün sind Pflicht für jeden Merge. | CI (GitHub Actions) + Branch-Schutz auf `main` | ☐ |
| E2 | Änderungen an Routing, Warnlogik, Datenschutz oder KI-Scope brauchen ein Review durch eine zweite Person. | CODEOWNERS | ☐ |
| E3 | Jede Regel in diesem Dokument ist mit einem Test verknüpft; fehlt der Test, bleibt der Status ☐/◐. | Tabelle oben | ◐ |
| E4 | Scope-Änderungen: Issue mit Label `scope-change`, mindestens 7 Tage Diskussion, Eintrag im CHANGELOG. | Issue-Vorlage `.github/ISSUE_TEMPLATE/scope-change.yml`, Label, `CHANGELOG.md`, Ablauf in `CONTRIBUTING.md` | ☑ |
| E5 | `SECURITY.md` (Meldeweg, Frist), `CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`. Meldungen nur über GitHub, keine eigene E-Mail-Adresse (Entscheidung Dezember 2026). | Dateien im Repo; Private Vulnerability Reporting aktiviert | ☑ |
| E6 | Schema-Prüfung der Feeds: Antwort passt nicht → Quelle gilt als ausgefallen (A4), nicht als „keine Warnung". Gilt für `mapData.json` (Liste von Objekten mit `id`) und für jedes Warnpolygon. | `warning_service_test.dart`, Gruppe „GUARDRAILS E6" | ☑ |
| E7 | Lizenz-Check bei neuen Abhängigkeiten (kein GPL/AGPL/LGPL/SSPL/EUPL, siehe `flutter_map_tile_caching`). | CI-Schritt `tool/check_licenses.py` prüft die LICENSE jedes Pakets aus `pubspec.lock` im Pub-Cache | ☑ |
| E8 | Haltungsdokument vor dem ersten Release veröffentlichen. | `docs/haltung.md` | ☐ |

## F. Recht und Veröffentlichung

- ☐ Haftungsdisclaimer (Text abgestimmt, juristisch geprüft)
- ☐ Impressum und Datenschutzerklärung (DSA/Store-Pflichten)
- ☐ Nutzungsbedingungen der Datenquellen (BBK/warnung.bund.de, DWD, Länder-Hochwasserportal, OSM/ODbL) geprüft und Namensnennung umgesetzt
- ☐ Klärung: Ist die App ein „Warnsystem" im rechtlichen Sinn oder nur ein Navigationshilfsmittel? (Formulierung in Store-Beschreibung und UI daran ausrichten)
- ☐ App-Store-Richtlinien geprüft (kein militärisches Framing)

---

## Offene Entscheidungen für die Maintainer
1. Schwellen aus A2 und A4 (6 h / 3 Quellen) mit dem Verhaltenstest bestätigen.
2. ~~B1: KI-Scope Punkt 4~~ — gestrichen.
3. ~~D3: Wer betreibt den Routing-Server?~~ Erledigt: On-Device-Routing (#17), kein Server mehr. ~~Startposition verwischen~~ — nein.
4. C2: Gate-Kriterien festlegen, bevor Phase 3 beginnt.
