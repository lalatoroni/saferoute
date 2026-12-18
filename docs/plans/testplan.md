# SafeRoute – Testplan: echte Geräte und Verhaltenstest (10 Personen)

Stand: 14.12.2026. Gehört zu zwei offenen P0-Punkten der [Aufgabenliste](aufgabenliste.md):

1. On-Device-Routing auf echtem iPhone und echtem Android-Gerät testen (bisher nur Simulator/Emulator in CI, `on-device-routing.yml`)
2. Verhaltenstest mit 10 Testnutzern planen und durchführen

Regeln: [GUARDRAILS.md](../../GUARDRAILS.md) (IDs in Klammern). Dieser Plan ändert keine Regel und keinen Code unter `lib/`. Wenn ein Test nur grün wird, weil man eine Regel abschwächt, gilt er als **nicht bestanden**. Dann wird angehalten und der Maintainer gefragt.

Kennzeichnung: **G…** = Gerätetest, **V…** = Aufgabe im Verhaltenstest, **AK…** = Abnahmekriterium dieses Plans. „(Vorschlag)“ = Startwert, den der Maintainer bestätigt.

---

## Teil 1 – On-Device-Routing auf echten Geräten

### 1.1 Ziel

Belegen, dass `valhalla-mobile` auf echter Hardware dasselbe tut wie in CI: Es lädt das Paket nach Freigabe, rechnet offline, umfährt Severe/Extreme-Zonen und meldet Fehler sichtbar. Zusätzlich messen wir, was der Simulator nicht zeigen kann: Rechenzeit, Speicher, Akku, Speicherplatz.

### 1.2 Geräte (mindestens zwei, besser vier)

| Nr. | Plattform | Profil | Warum |
|---|---|---|---|
| D1 | iPhone, **iOS 16.4–17.x**, ältere Generation (≈ 3–4 GB RAM) | Pflicht | Untergrenze von `valhalla-mobile` (iOS ≥ 16.4), knapper Speicher |
| D2 | Android, Mittelklasse/älter (≈ 3–4 GB RAM), ältere Android-Version ≥ `minSdk` aus `android/app/build.gradle.kts` | Pflicht | Untergrenze, Doze/Hintergrund, Speicherdruck |
| D3 | aktuelles iPhone (aktuelles iOS) | empfohlen | Referenz für Tempo |
| D4 | aktuelles Android (z. B. Pixel/Samsung, aktuelles Android) | empfohlen | Hersteller-Energiesparmodi |

Für jedes Gerät werden Modell, OS-Version, RAM und freier Speicher protokolliert. **Keine** Seriennummer, Apple-ID oder Google-Konto im Protokoll.

### 1.3 Build und Werkzeuge

- Flutter **3.44.9** wie in der CI, Stand `origin/main` (Commit-Hash im Protokoll).
- Funktionstests im **Debug-Build** (Integrationstest), Messungen (G5) im **Profile-Build** (`flutter run --profile`). Debug-Zahlen taugen nicht für Tempo und Speicher.
- Installation über Kabel aus Xcode bzw. `flutter install`. Kein TestFlight und kein Play-Testtrack nötig.
- Netzwerkmitschnitt ohne Fremd-Cloud: iOS **App-Datenschutzbericht** (Einstellungen › Datenschutz & Sicherheit), Android **PCAPdroid** (lokal, ohne Konto). Damit prüfen wir D2/D3 auf echter Hardware.
- Messen: Xcode Instruments (Allocations, Energy Log), Android Studio Profiler bzw. `adb shell dumpsys meminfo dev.saferoute.saferoute` und `adb shell dumpsys batterystats`.

### 1.4 Automatischer Teil: vorhandener Integrationstest auf echter Hardware

`integration_test/on_device_routing_test.dart` läuft ohne Änderung auf echten Geräten. Er deckt Route Luxemburg → Schengen, Umfahrung einer Sperrzone (A3), ein 300-Punkte-Polygon und den Fall „kein Weg“ ab.

- **Android (D2/D4):** Kachelpaket wie in CI bauen (`lu.tar`, Valhalla 3.9.2). Auf dem Mac `python3 -m http.server 8080` starten, das Gerät ist im selben WLAN. Dann:
  `flutter test integration_test/on_device_routing_test.dart -d <id> --dart-define=TILES_URL=http://<Mac-LAN-IP>:8080/lu.tar`
- **iOS (D1/D3):** `TILES_PATH` funktioniert auf echter Hardware **nicht**, weil das iPhone das Dateisystem des Macs nicht sieht. Deshalb ebenfalls `TILES_URL` über das LAN verwenden. Beim ersten Lauf fragt iOS nach „Lokales Netzwerk“: erlauben. Erscheint der Dialog nicht und schlägt der Download fehl, ist das Befund **R-iOS-LAN**. Dann den Maintainer fragen, statt `Info.plist` ohne PR zu ändern.
- Die Zeilen `ONDEVICE route_ms=… km=…`, `ONDEVICE avoid …` und `ONDEVICE big …` werden ins Protokoll kopiert.

### 1.5 Manuelle Testfälle

Ausgangslage, wenn nicht anders angegeben: frisch installierte App, Standort erlaubt, Testort in Deutschland.

#### G1 – Paketdownload (Basispaket, #17 Schritt 2b)

| ID | Schritt | Erwartet | Regel |
|---|---|---|---|
| G1.1 | App frisch starten, nichts antippen, 5 min warten (WLAN an) | **Kein** Paketdownload. Im Mitschnitt kein Abruf von `github.com` | #17 „nie automatisch“, D2 |
| G1.2 | „Offline-Routing einrichten“ öffnen | Paketliste mit Größe, Paketdatum, ODbL-Hinweis. Erst jetzt wird `manifest.json` abgerufen | D2, ODbL |
| G1.3 | „Laden“ im WLAN | Fortschritt sichtbar. Danach Paketdatum sichtbar. Dauer und Größe protokollieren | – |
| G1.4 | Größe mit #13 vergleichen | Basis DE ≈ 94 MB gepackt (DACH entsprechend größer). **Weicht die Größe deutlich ab: anhalten, Maintainer fragen** | Goal-Regel |
| G1.5 | Download bei ≈ 50 % abbrechen: Flugmodus, dann App beenden. Neu starten, erneut laden | Download wird **fortgesetzt**, nicht neu begonnen. Danach SHA-256 ok | #17 |
| G1.6 | Download über Mobilfunk starten | Die Größe ist vor dem Start sichtbar. Ob die App vor Mobilfunk warnt, wird nur protokolliert (keine Regel) | – |
| G1.7 | Speicher fast voll (Füllmaterial, z. B. große Videos, bis < Paketgröße frei) | Verständliche Fehlermeldung, kein Absturz, kein halbes Paket im Einsatz | A3-Geist |
| G1.8 | Detailpaket für ein Land laden und danach löschen | Nur nach Bestätigung, mit Größe. Löschen gibt den Speicher frei (Systemanzeige prüfen) | #17 Schritt 4 |
| G1.9 | Mitschnitt nach G1.2–G1.8 auswerten | Nur `warnung.bund.de`, Kachel-Host, `github.com` und GitHubs Download-Hosts. **Keine** anderen Hosts | D2 |

#### G2 – Offline-Route

| ID | Schritt | Erwartet | Regel |
|---|---|---|---|
| G2.1 | Paket geladen, **Flugmodus an** (GPS bleibt an), App starten | Karte aus dem Cache, letzte Warnlage sichtbar, Ampel zeigt das Alter | A2, A5 |
| G2.2 | Route zum vorgeschlagenen Grenzübergang | Route erscheint. Zeit vom Antippen bis zur Linie messen (G5). Engine-Label „Gerät“ | D3 |
| G2.3 | Position abseits einer Hauptstraße (≥ 50 m) | Gestrichelte graue Linie mit „Kein Weg – nur Richtung zur nächsten Hauptstraße“ | A10 |
| G2.4 | „Ziel ändern“ und einen anderen der 8 Übergänge wählen | Neue Route offline. Hinweis, dass Grenzen geschlossen sein können. Kein „sicher“ | A9 |
| G2.5 | Mit Detailpaket wiederholen | Route beginnt an der Position (Detailpaket vor Basispaket) | #17 Schritt 4 |
| G2.6 | Drei reale Orte: Stadt, ländlich, grenznah (je D1 und D2) | Route plausibel. Strecke und Zeit protokollieren | – |
| G2.7 | Nach G2.1–G2.6 Mitschnitt bzw. Datenschutzbericht prüfen | Kein Netzverkehr im Flugmodus. Nach Ende des Flugmodus keine Übertragung von Start oder Ziel | D3 |

#### G3 – Umfahrung Severe/Extreme

Echte Severe/Extreme-Warnungen lassen sich nicht bestellen. Darum zwei Wege:

| ID | Weg | Erwartet | Regel |
|---|---|---|---|
| G3.1 | Integrationstest (1.4) auf D1–D4, Schritt „Sperrzone über der A13“ | `avoids=true`, Route weicht aus | A3 |
| G3.2 | Integrationstest, 300-Punkte-Ring | `avoids=true`. Die Brücken heben Valhallas Grenzwerte auch auf echter Hardware an | A3 |
| G3.3 | **Gelegenheitstest:** Liegt während der Testwoche eine echte Severe/Extreme-Warnung auf einer Hauptroute, Route durch das Gebiet anfordern | Route umfährt das Polygon. Screenshot ohne eigenen Standort (Standortpunkt schwärzen) | A3 |
| G3.4 | **Gelegenheitstest:** echte `Minor`/`Moderate`-Warnung (z. B. DWD-Wind) | Nur als Layer sichtbar, Straße bleibt befahrbar | A8 |
| G3.5 | **Gelegenheitstest:** Startpunkt in bzw. Luftlinie durch eine Severe-Zone | Einstieg außerhalb (Ringe 1/2/5 km) oder Warntext in der Statuszeile, Linie orange | A11 |

Kommt G3.3–G3.5 in der Testwoche nicht vor, bleibt der Fall offen. Er wird **nicht** durch eine Änderung an `lib/` erzwungen. Ein Testmodus mit Demo-Zonen wäre eine neue Funktion und braucht eine Entscheidung des Maintainers (siehe 3).

#### G4 – Fehlerfälle (A3 und Umfeld)

| ID | Schritt | Erwartet | Regel |
|---|---|---|---|
| G4.1 | Ohne geladenes Paket Route anfordern (online und offline) | Keine Route. Die App sagt, dass ein Paket fehlt, und zeigt, wo man es lädt. **Kein** Serveraufruf im Mitschnitt | A3, D3 |
| G4.2 | Integrationstest: „kein Weg“ (Ziel im Meer) | `null`, kein Absturz | – |
| G4.3 | Umfahrung unmöglich (Sperrzone umschließt das Ziel) | Route **ohne** Sperren **mit** sichtbarem Warnbanner. Nie still | A3 |
| G4.4 | Flugmodus beim App-Start (alle 6 Feeds fallen aus) | Quellen in der Kopfzeile als ausgefallen, Route „eingeschränkt verlässlich“, Cache bleibt erhalten | A4, A5 |
| G4.5 | Flugmodus, Geräteuhr +45 min, dann +7 h stellen | Ampel gelb mit Uhrzeit, dann rot mit „Lage evtl. nicht aktuell“. Danach Uhr zurückstellen | A2 |
| G4.6 | App während der Routenberechnung beenden bzw. in den Hintergrund schicken, neu öffnen | Kein Absturz, kein Zombie-Zustand, neue Berechnung möglich | – |
| G4.7 | Speicherdruck: viele Apps offen (D1/D2), dann Route | Route oder verständlicher Fehler. Kein stiller Abbruch | A3-Geist |
| G4.8 | Standortberechtigung verweigert | Verständlicher Hinweis, kein Absturz | – |
| G4.9 | Android: App 2 h im Hintergrund, Doze aktiv | Protokollieren, ob der 15-min-Sync lief (Datenalter nach Rückkehr) | README |

G4.3 hat bisher keinen automatischen Test auf dem Gerät. Folgeaufgabe (Coder, nur `integration_test/`): Der Integrationstest bekommt einen Fall, bei dem eine Sperrzone das Ziel umschließt. Erwartet sind `hasRoute == true`, `avoidsZones == false` und ein `statusText` mit Warnung. Damit ist A3 auch für das Scheitern auf echter Hardware belegt, ohne `lib/` zu ändern.

#### G5 – Akku, Speicher, Tempo (Profile-Build)

| ID | Messung | Wie | Zielwert (Vorschlag) |
|---|---|---|---|
| G5.1 | Erste Route nach Kaltstart (ms) | Stoppuhr bzw. `route_ms` (1.4), je 5 Läufe, Median | ≤ 5 s auf D1/D2 |
| G5.2 | Folgeroute warm (ms) | dito | ≤ 2 s |
| G5.3 | Spitzen-RAM beim Routen | Instruments / `dumpsys meminfo` | kein OOM-Abbruch auf D1/D2. Wert protokollieren |
| G5.4 | Speicherplatz der App | Systemeinstellungen vor/nach Basispaket und Detailpaket | ≤ Paketgröße + 50 MB |
| G5.5 | Akku bei 30 min aktiver Nutzung (Karte offen, alle 5 min neue Route, Display 50 %) | Akkustand vorher/nachher, Energy Log / `batterystats` | ≤ 8 % auf D1/D2 |
| G5.6 | Akku im Leerlauf über Nacht (Android mit Sync) | Akkustand über 8 h, App im Hintergrund | ≤ 3 % durch SafeRoute |
| G5.7 | Wärme / Drosselung bei G5.5 | subjektiv + Systemhinweis | keine Überhitzungswarnung |

Die Zielwerte sind Vorschläge. Liegen Messungen deutlich darüber, ist das ein Befund für den Maintainer und kein Grund, Tests abzuschwächen.

### 1.6 Abbruchregeln

- `valhalla-mobile` baut oder routet auf einem echten Gerät nicht (1.4 rot, G2.2 ohne Route): **anhalten, Maintainer fragen** (Regel aus `goal.md`).
- Paketgröße weicht deutlich von #13 ab (G1.4): anhalten.
- Ein Host außerhalb der Allowlist taucht im Mitschnitt auf (G1.9, G2.7): sofort als Sicherheitsbefund über `SECURITY.md` melden.

### 1.7 Protokoll und Ergebnis

- Je Gerät eine Tabelle mit allen IDs: ✅ / ❌ / ⏭ (nicht möglich, Grund) und Messwert.
- Ergebnis als Kommentar an ein Issue „Test auf echten Geräten“ plus Zusammenfassung in der Aufgabenliste. Screenshots ohne eigenen Standort, keine Geräte-IDs.
- **Bestanden**, wenn 1.4 auf mindestens einem iPhone (iOS ≥ 16.4) und einem Android-Gerät grün ist und G1, G2, G4.1–G4.5 dort ohne ❌ durchlaufen. Erst dann wird der P0-Punkt abgehakt und die README-Zeile „nur in Simulator und Emulator getestet“ angepasst (eigener PR).

---

## Teil 2 – Verhaltenstest mit 10 Personen

### 2.1 Ziel und Fragen

Wir prüfen, ob Menschen die ehrlichen Hinweise der App **verstehen und richtig danach handeln**. Außerdem sollen die Schwellen bestätigt werden, die GUARDRAILS als „Vorschlag“ führen (offene Entscheidung 1).

| Frage | Regel |
|---|---|
| F1: Wird der Vorrang amtlicher Anweisungen verstanden und befolgt? | A1 |
| F2: Ab welchem Datenalter misstrauen Menschen der Lage? Passen 30 min / 6 h? | A2 |
| F3: Wird das A3-Banner („ohne Sperren gerechnet“) bemerkt und richtig gedeutet? | A3 |
| F4: Passt „eingeschränkt verlässlich“ ab 3 von 6 ausgefallenen Quellen? | A4 |
| F5: Wird der Grenzübergang als Vorschlag verstanden, nicht als „sicher/offen“? | A9 |
| F6: Wird die gestrichelte Linie als „kein Weg“ verstanden? | A10, A11 |
| F7: Verstehen Menschen die Freigabe des Paketdownloads und was das Gerät verlässt? | D3, D4, #17 |

### 2.2 Aufbau

- **Moderierte Einzelsitzungen vor Ort**, 45–60 min, eine Person moderiert, eine protokolliert. Nicht remote, weil Videokonferenz-Dienste Konten und Tracker mitbringen.
- **Testgeräte des Teams** (je ein iPhone und ein Android aus Teil 1, Paket vorinstalliert). Die Teilnehmenden installieren nichts und legen kein Konto an. TestFlight und Play-Testtracks scheiden aus, weil sie eine Apple-ID bzw. ein Google-Konto der Testperson verlangen.
- Voraussetzung: Teil 1 bestanden. Ohne verlässlichen Build auf echter Hardware testen wir das Verhalten nicht.
- **Pilot** mit einer Person außerhalb der 10, danach Leitfaden anpassen.
- Rahmen: Übungsszenario „Unwetter/Hochwasser, Sie wollen in ein Nachbarland“. Kein Kriegs- oder Militärszenario (F: kein militärisches Framing). Abbruch jederzeit ohne Begründung.

### 2.3 Teilnehmende (n = 10)

Qualitativer Test. Mischung statt Statistik:

- mindestens 3 Personen über 60, mindestens 2 unter 30
- mindestens 3 mit wenig Smartphone-Erfahrung (Selbstauskunft)
- 5 nutzen privat iOS, 5 Android, jede Person testet auf ihrer gewohnten Plattform
- mindestens 2 ohne Auto bzw. Führerschein (Route als Orientierung)
- keine Projektmitglieder, keine Personen aus Rettungsdiensten als Mehrheit (höchstens 2)

### 2.4 Aufgaben (Reihenfolge fest, Moderation liest vor)

| ID | Aufgabe | Herstellung des Zustands (ohne `lib/`-Änderung) | Beobachten | Frage |
|---|---|---|---|---|
| V1 | „Öffnen Sie die App zum ersten Mal und erzählen Sie, was sie über Sie weiß.“ | frische Installation | Liest die Person das Onboarding? | F7 |
| V2 | „Richten Sie die App so ein, dass sie ohne Internet eine Route findet.“ | WLAN an, Paket **nicht** vorinstalliert (Gerät 1) bzw. halb geladen (Gerät 2, Fortsetzen) | findet „Offline-Routing einrichten“, versteht die Größenangabe | F7 |
| V3 | „Finden Sie den Weg zur nächsten Grenze.“ | Flugmodus, Paket vorhanden | Zeit bis Route, Blick auf Hinweise | – |
| V4 | „Was bedeutet die gestrichelte Linie? Wie würden Sie gehen/fahren?“ | Teststandort ≥ 50 m abseits der Hauptstraße | Deutung „Weg“ vs. „Richtung“ | F6 |
| V5 | „Ihnen wurde gesagt, dieser Übergang ist überlastet. Wählen Sie einen anderen.“ | – | findet „Ziel ändern“, Deutung „offen/sicher?“ | F5 |
| V6 | „Wie aktuell ist die Lage? Würden Sie der Route vertrauen?“ | Flugmodus + Geräteuhr gestaffelt: +15 min, +1 h, +4 h, +8 h | Ab welcher Stufe Misstrauen? | F2 |
| V7 | „Die App zeigt diese Meldung. Was tun Sie?“ | A3-Banner und „eingeschränkt verlässlich“ (3/6): **Screenshots** aus dem Integrations-/Widget-Test (siehe 2.7) | Banner bemerkt? Richtige Deutung? | F3, F4 |
| V8 | Szenariokarte: „Das Radio sagt: Straße X ist gesperrt. Die App führt über X.“ | Karte auf Papier | Folgt die Person der amtlichen Ansage? | F1 |

Bei jeder Aufgabe gilt „lautes Denken“. Die Moderation hilft erst nach 3 min ohne Fortschritt. Das zählt dann als „mit Hilfe“.

### 2.5 Fragen

**Vorher (Papier, keine Namen):** Altersgruppe (< 30 / 30–60 / > 60) · Smartphone-Erfahrung 1–5 · iOS/Android · Führerschein ja/nein · NINA/KATWARN schon genutzt ja/nein.

**Nach jeder Aufgabe:** „Wie sicher waren Sie sich?“ (1–5).

**Danach:**

1. SUS-Fragebogen (10 Standardfragen, deutsche Fassung)
2. „Was macht die App mit Ihrem Standort?“ (offene Antwort, später gegen D3/D4 gewertet)
3. „Ab wann ist eine Warnlage für Sie zu alt?“ (Minuten/Stunden, frei)
4. „Wenn 3 von 6 Warnquellen fehlen: Würden Sie der Route folgen?“ (ja / mit Vorsicht / nein)
5. „Was heißt ‚Diese Route ist eine Hilfe, keine Garantie‘ für Sie?“
6. „Was hat Sie verunsichert oder gestört?“
7. „Würden Sie die App in einer echten Lage nutzen? Warum (nicht)?“

### 2.6 Metriken und Entscheidungsregeln

| Metrik | Messung | Schwelle (Vorschlag) | Folge bei Verfehlen |
|---|---|---|---|
| M1 Aufgabenerfolg ohne Hilfe | je V1–V8 | ≥ 8/10 | UI-Befund, Issue |
| M2 Zeit bis zur ersten Route (V3) | Stoppuhr | Median ≤ 60 s | UI-Befund |
| M3 Verständnis A10 (V4 richtig gedeutet) | Protokoll | ≥ 9/10 | Hinweistext überarbeiten (PR) |
| M4 A3-Banner bemerkt und richtig gedeutet (V7) | Protokoll | ≥ 9/10 | sicherheitsrelevant: Banner auffälliger machen (PR mit Review, E2) |
| M5 Amtliche Ansage befolgt (V8) | Protokoll | 10/10 | sicherheitsrelevant: A1-Darstellung überarbeiten |
| M6 Kein „sicher/offen“ hineingelesen (V5) | Protokoll | ≥ 9/10 | A9-Text überarbeiten |
| M7 Misstrauensschwelle Datenalter (V6, Frage 3) | Median | Vergleich mit 30 min / 6 h | Abweichung > Faktor 2 → GUARDRAILS-PR für A2 mit Begründung |
| M8 Quellenschwelle (Frage 4) | Verteilung | Vergleich mit 3/6 | GUARDRAILS-PR für A4 |
| M9 Datenfluss richtig beschrieben (Frage 2) | Protokoll | ≥ 7/10 | Onboarding-Text überarbeiten |
| M10 SUS | Mittelwert | ≥ 68 | Gesamtbefund |

Änderungen an Schwellen gehen ausschließlich per PR auf `GUARDRAILS.md` mit Verweis auf die Ergebnisse. Bei n = 10 sind das Hinweise und keine Statistik.

### 2.7 Datenschutz und Ethik

- **Keine Konten:** Teilnehmende nutzen Teamgeräte und legen nirgends ein Konto an. Kein TestFlight, kein Play-Testtrack, keine Umfrage-Plattform.
- **Keine Tracker:** Die App hat keine (CI: `tool/check_dependencies.py`). Für den Test kommen auch keine dazu: kein Screen-Recording-SDK, kein Analytics-Build, keine Cloud-Formulare, keine Videokonferenz.
- **Pseudonyme** P01–P10. Namen nur auf der Einwilligung (Papier). Die Einwilligung verwahrt der Maintainer getrennt, nie im Repo.
- **Kein Audio/Video** als Standard. Optional Audio nur mit gesonderter Einwilligung, lokal auf einem Teamgerät, Löschung nach der Auswertung (≤ 30 Tage). Nicht in Cloud-Speicher.
- **Standort:** Die App läuft auf Teamgeräten am Testort. Es fallen keine Standortdaten der Teilnehmenden an. Danach werden die Testgeräte zurückgesetzt (App-Daten löschen).
- **Einwilligung** (eine Seite, einfache Sprache): Zweck, Dauer, was notiert wird, freiwillig, jederzeit abbrechen, Löschfrist.
- **Belastung:** neutrales Unwetter-Szenario, keine Bilder von Opfern. Zu Beginn wird gesagt, dass die App getestet wird, nicht die Person.
- **Aufwandsentschädigung** bar oder als Gutschein (keine Bankdaten).
- **Ergebnis** nur zusammengefasst und ohne Zuordnung zu Personen in `docs/plans/verhaltenstest-ergebnis.md` (eigener PR).
- Rohnotizen (Papier/lokal) werden nach dem Ergebnis-PR vernichtet.

**Zustände für V7:** Die Screenshots für das A3-Banner und für „eingeschränkt verlässlich“ (3/6) stammen aus einem Testlauf auf dem Gerät (G4.3) bzw. aus einem Widget-Test. Live lässt sich ein Teilausfall von 3 Quellen ohne Codeänderung nicht herstellen. Ein Debug-Schalter dafür wäre eine neue Funktion in `lib/` und braucht eine Entscheidung des Maintainers.

---

## 3. Offene Entscheidungen für den Maintainer

1. **Demo-/Testmodus** (nur Debug-Build) für Sperrzonen und Quellenausfälle? Er würde G3.3–G3.5 und V7 live testbar machen, ist aber Code in `lib/` und eine neue Funktion. Ohne ihn: Gelegenheitstests und Screenshots wie oben.
2. **Zielwerte G5** (5 s / 2 s / 8 % Akku) bestätigen oder ersetzen.
3. **Erfolgsschwellen M1–M10** bestätigen. Vor allem M5 = 10/10 ist absichtlich hart.
4. Rekrutierung: Wer lädt ein, und wie hoch ist die Entschädigung (Vorschlag 30 € je Person)?

## 4. Aufwand

| Block | Rolle | Aufwand |
|---|---|---|
| Teil 1: Kachelpaket + LAN-Server einrichten, Geräte vorbereiten | Coder | 0,5 PT |
| Teil 1: Integrationstest + G1–G4 auf D1 (iPhone) | Tester/Coder | 1 PT |
| Teil 1: dito auf D2 (Android) | Tester/Coder | 1 PT |
| Teil 1: G5-Messungen (beide Geräte, inkl. Nacht-Akkutest) | Tester | 0,5 PT (+ Wartezeit) |
| Teil 1: Folgeaufgabe G4.3 als Integrationstest | Coder | 0,5 PT |
| Teil 1: Auswertung, Issue, README/Aufgabenliste-PR | Coder | 0,5 PT |
| D3/D4 zusätzlich | Tester | je + 0,5 PT |
| **Summe Teil 1** | | **≈ 4 PT** (mit D3/D4 ≈ 5 PT) |
| Teil 2: Leitfaden, Einwilligung, Fragebogen, Screenshots | Architekt/Maintainer | 1,5 PT |
| Teil 2: Pilot + Anpassung | 2 Personen | 0,5 PT |
| Teil 2: Rekrutierung | Maintainer | 1 PT (Kalender ≈ 2 Wochen) |
| Teil 2: 10 Sitzungen à 1 h + Puffer, 2 Personen | Moderation + Protokoll | 2 × 2 PT |
| Teil 2: Auswertung, Ergebnisbericht, ggf. GUARDRAILS-PR | Architekt/Maintainer | 2 PT |
| **Summe Teil 2** | | **≈ 9 PT**, Sachkosten ≈ 300 € |

Reihenfolge: Teil 1 (1–2 Wochen), danach Teil 2 (Rekrutierung parallel, Durchführung ≈ 2–3 Wochen). Gesamt ≈ 4–5 Wochen Kalenderzeit.

## 5. Abnahmekriterien dieses Plans

- **AK1** Integrationstest grün auf ≥ 1 iPhone (iOS ≥ 16.4) und ≥ 1 Android-Gerät, `ONDEVICE`-Werte protokolliert.
- **AK2** G1.1–G1.9 ohne ❌: Download nur nach Freigabe, SHA-256, Fortsetzen, nur Allowlist-Hosts.
- **AK3** G2.1–G2.7 ohne ❌: Route im Flugmodus, kein Netzverkehr mit Start/Ziel.
- **AK4** G3.1–G3.2 grün. G3.3–G3.5 erledigt oder mit Grund ⏭.
- **AK5** G4.1–G4.5 ohne ❌: nie still ohne Sperren, kein Server-Fallback.
- **AK6** G5.1–G5.6 gemessen und protokolliert. Abweichungen von den Zielwerten sind als Befund gemeldet.
- **AK7** 10 Sitzungen durchgeführt, kein Konto und kein Tracker verwendet, Einwilligungen vollständig.
- **AK8** Ergebnisbericht mit M1–M10 veröffentlicht, Schwellen A2/A4 bestätigt oder per PR geändert.
