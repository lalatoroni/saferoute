/// Kleine Geometrie für die erste Meile (GUARDRAILS A10, A11).
///
/// Punkte und Ringe als `[lon, lat]`. Die Rechnung ist flach (lokal
/// equirektangulär); für Strecken bis einige zehn Kilometer reicht das,
/// und sie ist deterministisch und ohne Abhängigkeiten.
library;

import 'dart:math';

const _earthKm = 6371.0;

/// Großkreis-Entfernung in Kilometern.
double distanceKm(List<double> a, List<double> b) {
  final dLat = _rad(b[1] - a[1]);
  final dLon = _rad(b[0] - a[0]);
  final h = pow(sin(dLat / 2), 2) +
      cos(_rad(a[1])) * cos(_rad(b[1])) * pow(sin(dLon / 2), 2);
  return 2 * _earthKm * asin(sqrt(h));
}

/// Punkt [km] Kilometer von [from] in Richtung [bearingDeg] (0 = Nord).
List<double> offsetKm(List<double> from, double km, double bearingDeg) {
  final b = _rad(bearingDeg);
  final dLat = km * cos(b) / _earthKm;
  final dLon = km * sin(b) / (_earthKm * cos(_rad(from[1])));
  return [from[0] + _deg(dLon), from[1] + _deg(dLat)];
}

/// Liegt [p] im Ring [ring]? (Strahlverfahren; Rand zählt als innen nicht
/// garantiert, für Warnzonen ohne Bedeutung.)
bool pointInRing(List<double> p, List<List<double>> ring) {
  if (ring.length < 3) return false;
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i], b = ring[j];
    if ((a[1] > p[1]) != (b[1] > p[1]) &&
        p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]) {
      inside = !inside;
    }
  }
  return inside;
}

/// Berührt die Strecke [a]–[b] den Ring [ring]? Wahr, wenn ein Endpunkt
/// innen liegt oder die Strecke eine Kante schneidet.
bool segmentTouchesRing(
    List<double> a, List<double> b, List<List<double>> ring) {
  if (ring.length < 3) return false;
  if (pointInRing(a, ring) || pointInRing(b, ring)) return true;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    if (_segmentsIntersect(a, b, ring[j], ring[i])) return true;
  }
  return false;
}

bool _segmentsIntersect(
    List<double> p1, List<double> p2, List<double> q1, List<double> q2) {
  final d1 = _cross(q1, q2, p1);
  final d2 = _cross(q1, q2, p2);
  final d3 = _cross(p1, p2, q1);
  final d4 = _cross(p1, p2, q2);
  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }
  return (d1 == 0 && _onSegment(q1, q2, p1)) ||
      (d2 == 0 && _onSegment(q1, q2, p2)) ||
      (d3 == 0 && _onSegment(p1, p2, q1)) ||
      (d4 == 0 && _onSegment(p1, p2, q2));
}

double _cross(List<double> a, List<double> b, List<double> c) =>
    (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);

bool _onSegment(List<double> a, List<double> b, List<double> p) =>
    min(a[0], b[0]) <= p[0] &&
    p[0] <= max(a[0], b[0]) &&
    min(a[1], b[1]) <= p[1] &&
    p[1] <= max(a[1], b[1]);

double _rad(double d) => d * pi / 180;
double _deg(double r) => r * 180 / pi;
