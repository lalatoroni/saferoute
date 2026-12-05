#!/usr/bin/env python3
"""GUARDRAILS D1: Keine Tracking-, Analytics-, Crash-Reporting- oder Werbe-SDKs.

Prüft alle Pakete in pubspec.lock (auch transitive) gegen eine Sperrliste.
Treffer -> Exit-Code 1. Ausnahmen nur per Pull Request mit Begründung in ALLOW.
"""
import re
import sys
from pathlib import Path

DENY = [
    "firebase", "analytics", "crashlytics", "sentry", "bugsnag", "datadog",
    "amplitude", "mixpanel", "segment", "posthog", "appsflyer", "adjust_sdk",
    "branch_sdk", "facebook", "google_mobile_ads", "admob", "applovin",
    "unity_ads", "onesignal", "instabug", "newrelic", "appcenter", "clarity",
    "smartlook", "hotjar", "telemetry", "tracking",
]
# Paketname -> Begründung (bewusst freigegebene Ausnahmen)
ALLOW = {}

lock = Path(__file__).resolve().parent.parent / "pubspec.lock"
packages = re.findall(r"^  ([a-z0-9_]+):\s*$", lock.read_text(), re.MULTILINE)
if not packages:
    sys.exit("pubspec.lock enthält keine Pakete – Format geändert?")

hits = sorted(p for p in packages
              if p not in ALLOW and any(d in p for d in DENY))
if hits:
    print("Gesperrte Pakete gefunden (GUARDRAILS D1):")
    for p in hits:
        print(f"  - {p}")
    sys.exit(1)
print(f"OK: {len(packages)} Pakete geprüft, keine Tracking-/Analytics-/Werbe-SDKs.")
