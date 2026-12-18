# SafeRoute – Projektkonzept
**Offline-KI-Fluchtrouten-App für die Zivilbevölkerung**
Version 0.4 | Dezember 2026 | Status: Phase 1 in Umsetzung (On-Device-Routing umgesetzt, #17)

---

## 1. Vision & Elevator Pitch

> *„SafeRoute ist die erste Krisen-App, die nicht nur warnt – sondern dich persönlich und offline durch die Krise navigiert. Verlässlich. Einfach. Ohne Cloud."*

Menschen in Krisensituationen (Krieg, Naturkatastrophen, Blackout) haben kein Tool, das ihre persönliche Situation kennt. NINA warnt – aber zeigt keine Route. Google Maps braucht Internet. SafeRoute kombiniert Offline-Navigation, on-device KI und verifizierte Behörden-Daten zu einer einzigen, radikal einfach bedienbaren App – für jeden Bürger, nicht für Behörden.

**Kernversprechen:** Eine Route. Ein Ziel. Immer aktuell. Immer offline-fähig.

---

## 2. Problem

| Problem | Konsequenz heute |
|---|---|
| Warn-Apps (NINA, Katwarn) haben kein Routing | Nutzer wissen, dass Gefahr besteht – aber nicht wie sie wegkommen |
| Navigations-Apps (Google Maps) brauchen Internet | Im Krisenfall fällt Mobilnetz oft aus |
| Keine Personalisierung | App kennt weder Fahrzeug noch Familiensituation |
| Militärische/polizeiliche Sperren nicht abgebildet | Standardrouten führen in Gefahrenzonen |
| Offizielle APIs haben Latenz | Gefahrenlagen ändern sich schneller als Behörden-Feeds |

---

## 3. Lösung – Was SafeRoute macht

### Kernfunktionen (MVP)

1. **Eine Fluchtroute** – Das System berechnet automatisch die kürzeste sichere Route. Keine Auswahl zwischen A/B/C. Der Nutzer wählt nur das Zielland.
2. **Persönliches Profil** – Fahrzeug, Tankgröße, Personenanzahl, Gepäck → beeinflusst Routenwahl aktiv
3. **Offline-KI-Assistent** – Gemma 4 (2B) lokal auf dem Gerät: Fragen stellen, Situationsanalyse, Entscheidungshilfe
4. **Gefahren-Layer** – Echtzeit-Warnungen von NINA, KATWARN, GDACS, DWD als Overlay auf der Karte
5. **Background-Sync** – App aktualisiert Gefahrendaten im Hintergrund ohne aktive Öffnung. Letzter Sync-Zeitpunkt immer prominent sichtbar.
6. **Social-Gefahren-Layer (Anzeige, kein Routing-Einfluss)** – Öffentliche Social-Media-Signale (Telegram, X) werden on-device auf Plausibilität geprüft (Anti-Fake) und erscheinen ab Score ≥ 70 als eigener, klar gekennzeichneter Gefahren-Layer auf der Karte. **Ins Routing fließen sie zunächst nicht ein.** Routing-Einfluss ist eine separate, spätere Entscheidung — erst nachdem ein adversarialer Red-Team-Test gezeigt hat, dass die Anti-Fake-Pipeline gezielte Falschmeldungen zuverlässig abweist (siehe Roadmap Phase 3). Der Nutzer sieht einen einzeiligen Hinweis: *„Soziale Quellen angezeigt."* oder *„Nur Behördendaten."*

### Routing-Gewichtungslogik (intern, nicht sichtbar für Nutzer)

```
Quelle                        | Gewicht | Bedingung
------------------------------|---------|------------------------------------------------
NINA                          |   10    | Immer
KATWARN                       |    9    | Immer
GDACS / DWD                   |    8    | Immer
Social Media (verifiziert)    |    5    | GESPERRT bis Red-Team-Test bestanden (Phase 3b);
                              |         | danach: Anti-Fake-Score ≥ 70
Social Media (nicht verifiz.) |    0    | Nie Routing-Einfluss (nur ggf. Anzeige-Layer)
```

**Schweregrad-Filter (seit Anbindung aller amtlichen Feeds, Phase 1):** Nur
Warnungen mit CAP-Schweregrad `Severe` oder `Extreme` sperren Straßen
(`exclude_polygons`). `Minor` und `Moderate` erscheinen als Kartenlayer ohne
Routing-Wirkung. Grund: An einem gewöhnlichen Sturmtag deckt der DWD-Feed
allein halb Deutschland ab — ohne diesen Filter fände die Routing-Engine
überhaupt keine Route mehr. Der Filter ist damit keine Abschwächung der
konservativen Gewichtung, sondern ihre Voraussetzung.

Anti-Fake-Prüfung (on-device, Gemma 2B): Geo-Konsistenz · Zeitfenster (≤ 2h) · Quellenstreuung (≥ 3 unabh. Accounts) · Clickbait-Erkennung → Score 0–100; Anzeige im Layer nur ab Score ≥ 70.

**Bekannte Grenze (ehrlich benannt):** Ein 2B-Modell kann koordinierte Desinformation nicht zuverlässig erkennen. Wer mit wenigen Accounts und Geo-Tags Fluchtrouten umleiten kann, ist das zentrale Bedrohungsszenario dieser App — deshalb Anzeige vor Einfluss, und Einfluss nur nach bestandenem Red-Team-Test.

UI-Hinweis: Einzeiliger, nicht-modaler Text — *„Route aktualisiert."* + *„Soziale Quellen angezeigt."* / *„Nur Behördendaten."*

### Erweiterungen (Post-MVP)

- Familien-Tracking: Wo sind meine Kontakte?
- Mehrsprachigkeit (140+ Sprachen via Gemma 4)
- Kamera-Funktion: Schild fotografieren → KI übersetzt und erklärt
- Crowdsourced Sperrzonen (Community-Meldungen)

---

## 4. Zielgruppe

**Primär: B2C – Einfache Zivilbevölkerung im DACH-Raum**

> SafeRoute gehört allen — kostenlos, open source, ohne Institutionen als Mittler. Behördenprojekte erreichen den normalen Bürger strukturell kaum. Diese App ist direkt für die Menschen gemacht.

| Segment | Beschreibung | Bedürfnis |
|---|---|---|
| Familien mit Kindern | Sicherheitsorientiert, wenig Technik-Affinität | Einfache Bedienung, Familienkoordination |
| Pendler / Stadtbewohner | Alltäglich mobil, bewusst für Risiken | Schnelle Nutzung im Notfall |
| Outdoor / Reisende | Oft offline unterwegs | Zuverlässige Offline-Navigation |
| Ältere Generation | Hohe Krisenangst seit Ukraine-Krieg | Sehr einfache UI, große Schrift |
| Expats & Touristen | International, Sprachbarriere | Mehrsprachigkeit, grenzübergreifend |

---

## 5. Alleinstellungsmerkmale (USPs)

1. **Offline-fähig** – funktioniert ohne Internet- und Mobilfunkverbindung (solange das Gerät Akku hat)
2. **Radikal einfach** – eine Route, eine Entscheidung (Zielland), kein Overload
3. **Persönliches Profil beeinflusst Route** – kein anderes Tool macht das
4. **KI lokal auf dem Gerät** – keine Daten in die Cloud, volle Privatsphäre
5. **Transparente Datenaktualität** – Sync-Zeitstempel immer sichtbar, nicht versteckt
6. **Open Source** – Code-Transparenz als ethische Grundlage, nicht als Marketingstrategie
7. **DACH-spezifisch** – Deutsche, österreichische und Schweizer Behörden-APIs integriert

---

## 6. UX-Prinzipien

> Basierend auf verhaltenspsychologischen Erkenntnissen (Kahneman: System-1-Denken in Stresssituationen)

- **Ein Bildschirm, eine Aktion** – keine Menüs im Krisenmoment
- **Erster Onboarding-Screen = Vertrauensvertrag** – keine Willkommensbotschaft, sondern klare Aussage: *„Hier ist genau, was diese App über dich weiß – und was sie nie wissen wird."*
- **Routenänderungen still kommunizieren** – *„Route aktualisiert."* – kein Modal, kein Alert, kein Alarm
- **Sync-Zeitstempel prominent** – oben, immer sichtbar, kein Untermenü
- **Große Schrift, hoher Kontrast** – funktioniert mit zitternden Händen, auf hellem Sonnenlicht

---

## 7. Technischer Stack

```
┌─────────────────────────────────────────┐
│              SafeRoute App              │
│         (Flutter – iOS & Android)       │
├──────────────┬──────────────────────────┤
│ Offline-Kern │ Online-Layer (optional)  │
│              │                          │
│ OSM-Karten   │ NINA / KATWARN API       │
│ Valhalla     │ GDACS / DWD              │
│ Gemma 4 (2B) │ Telegram / X (Anzeige)   │
│ SQLite lokal │ Background-Sync Service  │
└──────────────┴──────────────────────────┘
```

| Komponente | Technologie | Lizenz | Kosten |
|---|---|---|---|
| App-Framework | Flutter | Open Source | kostenlos |
| Offline-Karten | OpenStreetMap | ODbL | kostenlos |
| Routing-Engine | Valhalla | MIT | kostenlos |
| On-Device KI | Gemma 4 (2B) | Apache 2.0 | kostenlos |
| Gefahren-Feeds | NINA, KATWARN, GDACS, DWD | Öffentlich | kostenlos |
| Social-Layer | Telegram API, X API | Lizenzpflichtig | offen — X-API-Preise sind erheblich; ggf. nur Telegram, Entscheidung vor Phase 3 |
| Datenbank lokal | SQLite | Open Source | kostenlos |

### KI-Scope (fixiert – nicht erweiterbar ohne explizite Entscheidung)

Gemma 2B beantwortet in SafeRoute genau drei Dinge (Punkt 4 gestrichen) (identische Liste im Design-Doc — dieses Dokument ist die Quelle der Wahrheit):
1. **Situationsfragen des Nutzers** – „Ist diese Route sicher?" / „Was soll ich mitnehmen?"
2. **Anti-Fake-Analyse für den Social-Gefahren-Layer** – Vollständige Plausibilitätsprüfung (Geo, Zeit, Quellenstreuung, Sprache) → Vertrauens-Score 0–100; Anzeige nur ab ≥ 70
3. **Plausibilitätsprüfung Social-Signale für Routing-Einfluss** – GESPERRT bis Red-Team-Test bestanden (Phase 3b)
4. ~~**Routenentscheidungslogik**~~ – **gestrichen (Dezember 2026, GUARDRAILS B1).** Die Routenwahl bleibt deterministischer Code (Schweregrad-Filter + Gewichtungstabelle, siehe oben). Ein 2B-Modell kann halluzinieren; über Straßen in einer Krise entscheidet es deshalb nicht.

Alles andere ist kein KI-Problem.

### Technische Kennzahl (KPI Phase 1)

> **Maximale Sync-Latenz: ≤ 15 Minuten** im Hintergrund (technisches Minimum von Android WorkManager) — zusätzlich frische Daten bei jedem App-Start.
> Wird in Phase 2 gemessen und dokumentiert. Hinzu kommt die nicht beeinflussbare Latenz der Behörden-Feeds selbst.

---

## 8. Datenschutz & Rechtliches

| Bereich | Ansatz |
|---|---|
| GPS-Daten | Nur lokal gespeichert, nie in Cloud |
| Nutzerprofil | Opt-in, lokal verschlüsselt |
| Social-Media-Daten | Nur Anzeige-Layer (Phase 3a); Routing-Einfluss gesperrt bis zum Red-Team-Gate (C1). Nie gespeichert, nie an Nutzer ausgegeben |
| DSGVO | Datenschutz-Folgenabschätzung (DSFA) vor Launch |
| Haftung | Klarer Disclaimer: App ist Hilfestellung, keine Garantie |
| OSM-Lizenz | ODbL-Attribution in der App |
| Verteilung | Kein App Store (Entscheidung Dezember 2026): Installation aus dem Quellcode auf eigene Verantwortung. Impressum und Datenschutzerklärung bleiben vorgesehen |
| Open Source | Vollständige Code-Transparenz auf GitHub – ethische Grundlage, keine PR-Maßnahme |

---

## 9. Roadmap

```
Phase 1 – Fundament (Monate 1–3)              [Hobby | Experiment]
├── [x] GitHub Repository aufsetzen (Public, MIT)
├── [x] README mit Vision + Roadmap
├── [x] Offline-Karte integrieren (OSM)
│       Korridor um die Route (Zoom 8–14) + Cache beim Betrachten.
│       Vollständiges DACH-Paket (mehrere GB) bleibt Phase 2.
├── [x] Basis-Routing mit Valhalla
├── [x] NINA-API + KATWARN anbinden
│       Über warnung.bund.de/api31 zusätzlich BIWAPP, DWD,
│       Hochwasserportal und Polizeimeldungen.
└── [ ] → Phase 1 ist ein Experiment, kein Launch.
        Ziel: 10 Testnutzer in simulierter Stresssituation.

Phase 2 – KI & Profil (Monate 4–6)            [Hobby+]
├── Gemma 4 (2B) on-device integrieren
├── KI-Scope fixiert umsetzen (3 Funktionen, nicht mehr)
├── Nutzerprofil (Fahrzeug, Personen, Gepäck)
├── Eine Route mit Profil-Logik + Landauswahl
├── Background-Sync + Timestamp UI
└── Sync-Latenz messen → KPI ≤ 15 Min. validieren

Phase 3a – Social-Gefahren-Layer, nur Anzeige (Monate 7–9)   [Open Source Launch]
├── Telegram-Feed anbinden (öffentliche Geo-getaggte Posts; X abhängig von API-Kosten)
├── Anti-Fake-Pipeline on-device (Gemma 2B): Geo · Zeit · Quellenstreuung · Sprache
├── Gefahren-Layer Karte: verifizierte Social-Meldungen sichtbar machen (Score ≥ 70)
├── UI-Hinweis: „Soziale Quellen angezeigt." / „Nur Behördendaten." (einzeilig, kein Modal)
├── KEIN Routing-Einfluss sozialer Signale in dieser Phase
└── Community-Onboarding + Contributor Guidelines

Phase 3b – Social-Routing-Einfluss (nur nach bestandenem Gate)
├── Adversarialer Red-Team-Test: gezielte Fake-Kampagnen gegen die Anti-Fake-Pipeline
├── Gate: Pipeline weist koordinierte Falschmeldungen nachweislich zuverlässig ab
├── Erst danach: Gewichtungslogik aktivieren (verifizierte Signale, Score ≥ 70)
└── Verhaltenstest: mit vs. ohne Social Routing

Phase 4 – Skalierung (ab Monat 10)            [ggf. Prototype Fund]
├── Veröffentlichung als Quellcode-Release (kein App Store)
├── Mehrsprachigkeit (DE/AT/CH/EN)
├── Post-Krisen-Feedback-Schleife aktivieren
└── Barrierefreiheit prüfen (große Schrift, Kontrast, Screenreader)
```

---

## 10. Post-Krisen-Feedback-Schleife

> Empfehlung aus verhaltenspsychologischer Forschung: Der wertvollste Datenpunkt ist nicht die Performance der App während der Krise – sondern das Nutzerverhalten danach.

Nach jeder dokumentierten Nutzung in einer realen Krisenlage:
- Was hat funktioniert?
- Was hat verwirrt?
- Was haben Nutzer tatsächlich getan – vs. was die App empfohlen hat?

**Format:** Opt-in In-App-Umfrage, 3 Fragen, 48h nach Krisenende auslösbar.
**Zweck:** Produkt-Iteration auf Basis echter Evidenz, nicht Annahmen.

---

## 11. Open Source Haltung

SafeRoute ist und bleibt Open Source — nicht als Marketingstrategie, sondern als ethische Grundlage.

**Kostenlos. Für alle. Ohne Ausnahme.** SafeRoute hat kein Freemium-Modell, keine Premium-Stufe, keine Paywall. Eine App für Krisensituationen darf nicht davon abhängen, ob jemand ein Abo bezahlt hat.

**MIT-Lizenz.** Jeder kann den Code lesen, prüfen, forken, verbessern. Keine versteckten Algorithmen, keine Black-Box-Entscheidungen über Routen.

**Warum das wichtig ist:** Eine App, die Menschen in Krisensituationen navigiert, muss vollständig transparent sein. Code-Transparenz ist hier kein Nice-to-have, sondern Voraussetzung für Vertrauen.

**Haltung gegenüber externen Interessen:** Wenn kommerzielle oder staatliche Interessen an SafeRoute herantreten, gilt: Open-Source-Lizenz und Community-Governance haben Vorrang. Schriftliche Haltungsdefinition wird vor dem ersten Release veröffentlicht.

**Contributor-Prinzipien:**
- Keine Features ohne explizite Entscheidung (Anti-Scope-Creep)
- KI-Scope bleibt fixiert — Erweiterungen nur durch dokumentierten Community-Entscheid
- Sicherheitslücken werden öffentlich disclosed, nicht still gepatcht

---

## 12. Risiken

| Risiko | Wahrscheinlichkeit | Maßnahme |
|---|---|---|
| Falsche Routen im Krisenfall | Mittel | Disclaimer + konservative Gewichtungslogik + Latenz-KPI |
| Social-Media-Signal erzeugt Fehlerroute | Mittel | Phase 3a: Social-Signale haben grundsätzlich KEINEN Routing-Einfluss (nur Anzeige-Layer) |
| Fake-Meldung übersteht Anti-Fake-Prüfung | Mittel | Routing-Einfluss erst nach bestandenem Red-Team-Test (Phase 3b); Score ≥ 70 + Quellenstreuung nur als Anzeige-Schwelle |
| Datenschutzverletzung | Niedrig | Alles lokal, Social-Daten nie gespeichert, DSFA vor Launch |
| Scope Creep | Hoch | KI-Scope fixiert (3 Funktionen), Phase-by-Phase, kein Feature ohne Entscheidung |
| Vertrauensverlust durch stille Routenänderung | Mittel | Einzeiliger UI-Hinweis „Route aktualisiert." – kein Modal |
| Externe Interessen nach Wachstum | Mittel | Open Source + schriftliche Haltungsdefinition vor erstem Release |
| App Store Ablehnung | Niedrig | Frühzeitig Richtlinien prüfen, kein militärisches Framing |

---

## 13. Nächste Schritte

Erledigt: Repository (public, MIT), README, Flutter-Grundgerüst, OSM-Karte, KI-Scope fixiert, Onboarding als Datentransparenz-Statement, On-Device-Routing (#17).

Offen (Details und Prioritäten: [docs/plans/aufgabenliste.md](docs/plans/aufgabenliste.md)):

- [ ] On-Device-Routing auf echtem iPhone und echtem Android-Gerät testen
- [ ] Tile-Server wählen, `TILE_URL` setzen
- [ ] Ersten Verhaltenstest planen und durchführen (10 Probanden, simulierter Stress, Phase 1 Ende)
- [ ] Haltungsdokument schreiben: Was tun wir, wenn Interessen kommen?
- [ ] Rechtlichen Disclaimer formulieren
- [ ] Ersten Entwicklungspartner / Mitstreiter suchen

---

*Dokument erstellt: April 2026 | Version 0.3 (Juli 2026) | Überarbeitet nach Beratungsrunden 1–4*
*Änderungen v0.3: Routing-Engine einheitlich Valhalla (statt GraphHopper); KI-Scope-Liste mit Design-Doc abgeglichen (dieses Dokument ist die Quelle der Wahrheit); Social-Signale in Phase 3a nur als Anzeige-Layer, Routing-Einfluss erst nach Red-Team-Gate (Phase 3b); unverifizierte Signale nie mit Routing-Einfluss; „100% offline / ohne Strom"-Formulierung korrigiert; X-API-Kosten realistisch eingestuft.*
*Änderungen v0.4: Routing läuft auf dem Gerät (Valhalla über `valhalla-mobile`, iOS ab 16.4); Routing-Pakete werden per CI gebaut und als GitHub-Release veröffentlicht; kein Routing-Server mehr (#17).*
*Nächste Review: nach Phase 1 (Verhaltenstest abgeschlossen)*
