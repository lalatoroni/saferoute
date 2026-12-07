import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/services/first_mile.dart';

/// Luftlinie von der Position zur nächsten Hauptstraße (GUARDRAILS A10).
///
/// Bewusst anders als die Route: dünn, gestrichelt, grau statt türkis, mit
/// Hinweis am Mittelpunkt. Führt sie durch eine Gefahrenzone (A11), ist sie
/// orange.
class FirstMileLayer extends StatelessWidget {
  static const _grey = Color(0xFFB8C4D4);
  static const _orange = Color(0xFFFF6B35);

  final FirstMile firstMile;

  const FirstMileLayer({super.key, required this.firstMile});

  /// Linienmuster, das sich nie mit der durchgezogenen Route verwechseln lässt.
  static final pattern = StrokePattern.dashed(segments: const [10, 8]);

  @override
  Widget build(BuildContext context) {
    if (!firstMile.isShown) return const SizedBox.shrink();
    final from = LatLng(firstMile.from[1], firstMile.from[0]);
    final entry = LatLng(firstMile.entry[1], firstMile.entry[0]);
    final mid = LatLng(
      (from.latitude + entry.latitude) / 2,
      (from.longitude + entry.longitude) / 2,
    );
    final color = firstMile.isWarning ? _orange : _grey;

    return Stack(
      children: [
        PolylineLayer(
          polylines: [
            Polyline(
              points: [from, entry],
              color: color,
              strokeWidth: 2.5,
              pattern: pattern,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: mid,
              width: 190,
              height: 40,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xE60C0F18),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: color),
                ),
                child: Text(
                  FirstMile.hint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: color, fontSize: 10, height: 1.2),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
