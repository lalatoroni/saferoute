# Sicherheit

SafeRoute navigiert Menschen in Krisenlagen. Ein Fehler kann hier mehr sein als ein Bug. Deshalb gilt:

## Was als Sicherheitsproblem zählt

- klassische Sicherheitslücken (z. B. Daten verlassen das Gerät an einen nicht erlaubten Host, Umgehung der Host-Allowlist, Schadcode über Abhängigkeiten)
- **Sicherheitsrelevante Fehlfunktionen**, z. B.:
  - eine Route führt durch eine aktive schwere Gefahrenzone, ohne dass die App warnt
  - Warnungen verschwinden still, oder eine unvollständige Lage wird als vollständig angezeigt
  - falsche oder irreführende Angaben zu Grenzübergängen
- Datenschutzverstöße gegen [`docs/privacy.md`](docs/privacy.md) oder die Regeln D1–D7 in [`GUARDRAILS.md`](GUARDRAILS.md)

## Wie melden

Bitte **vertraulich** über GitHub: Reiter **Security → Report a vulnerability** in diesem Repository (Private Vulnerability Reporting ist aktiviert).
Keine Details in öffentlichen Issues, solange es keinen Fix gibt.

Hilfreich: betroffene Version/Commit, Schritte zum Nachstellen, erwartetes und tatsächliches Verhalten, bei Routenfehlern Start, Ziel und Uhrzeit (gern gerundet).

## Fristen

| Schritt | Ziel |
|---|---|
| Eingangsbestätigung | innerhalb von 7 Tagen |
| erste Einschätzung (Schwere, betroffene Versionen) | innerhalb von 14 Tagen |
| Fix oder dokumentierte Abhilfe | innerhalb von 90 Tagen, bei krisenrelevanten Fehlern so schnell wie möglich |

SafeRoute ist ein Freizeitprojekt in Phase 1. Die Fristen sind Zusagen nach bestem Bemühen.

## Offenlegung

Sicherheitslücken werden **öffentlich offengelegt, nicht still gepatcht** (Projektkonzept §11): Nach dem Fix erscheint ein GitHub Security Advisory und ein Eintrag im [`CHANGELOG.md`](CHANGELOG.md), mit Dank an die meldende Person, wenn gewünscht.
