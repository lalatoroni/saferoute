# Mitmachen bei SafeRoute

Danke für dein Interesse. SafeRoute ist eine Krisen-Navigations-App. Deshalb gelten ein paar Regeln strenger als in anderen Projekten.

## Grundsätze (aus dem Projektkonzept §11)

- **Keine Features ohne explizite Entscheidung.** Neue Funktionen und jede Änderung am KI-Scope laufen über ein Issue mit Label `scope-change` (siehe unten).
- **Sicherheitslücken werden öffentlich offengelegt**, nicht still gepatcht. Meldeweg: [`SECURITY.md`](SECURITY.md).
- **Privatsphäre zuerst.** Keine Tracking-, Analyse-, Crash- oder Werbe-SDKs, keine neuen Netzwerkziele ohne Änderung an `NetworkPolicy` und [`docs/privacy.md`](docs/privacy.md).
- **MIT bleibt MIT.** Keine Abhängigkeiten unter GPL/AGPL/LGPL/SSPL/EUPL.

## Regeln mit Nummer

[`GUARDRAILS.md`](GUARDRAILS.md) listet alle verbindlichen Regeln mit ID (z. B. A2, D2, E6), prüfbarer Bedingung und Test. Wenn dein Beitrag eine Regel umsetzt oder berührt:

- nenne die ID im PR-Titel oder in der Beschreibung,
- aktualisiere den Status in `GUARDRAILS.md` und in [`docs/plans/aufgabenliste.md`](docs/plans/aufgabenliste.md),
- verknüpfe die Regel mit einem Test. Ohne Test bleibt der Status ☐ oder ◐.

## Ablauf

1. **Issue zuerst** bei allem, was über einen kleinen Fix hinausgeht.
2. **Ein Thema pro Branch und PR**, z. B. `feat/guardrails-a9-...`, `fix/...`, `docs/...`.
3. **Tests schreiben.** Entscheidungslogik gehört in reine Dart-Klassen unter `lib/core/` (Uhr und Daten hereinreichen, Schwellen als `static const`), Widgets nur zum Anzeigen. Unit-Tests decken jede Grenze ab (knapp darunter, genau, knapp darüber).
4. **CI muss grün sein**, sonst ist kein Merge möglich (Branch-Schutz auf `main`):
   - Datenschutz-Check der Abhängigkeiten (`tool/check_dependencies.py`, D1)
   - Lizenzprüfung (`tool/check_licenses.py`, E7)
   - `flutter analyze` ohne Befund (auch `info` zählt)
   - `flutter test`
5. **PR-Beschreibung auf Deutsch**: was sich ändert, gefundene Bugs, Tests mit Anzahl, und ehrlich, was **nicht** geprüft wurde (z. B. kein Gerätetest).

Die CI nutzt **Flutter 3.44.9** (fest gepinnt, siehe `.github/workflows/ci.yml`). Lokal am besten dieselbe Version.

```bash
flutter pub get
flutter analyze
flutter test
python3 tool/check_dependencies.py
python3 tool/check_licenses.py
```

## Scope-Änderungen (GUARDRAILS E4)

1. Issue mit der Vorlage **„Scope-Änderung"** öffnen (Label `scope-change`).
2. Mindestens **7 Tage** Diskussion, bevor ein PR gemerged wird.
3. Eintrag im [`CHANGELOG.md`](CHANGELOG.md) mit Verweis auf das Issue.

## Verhalten

Es gilt der [Verhaltenskodex](CODE_OF_CONDUCT.md).
