import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:saferoute/core/services/first_mile.dart';
import 'package:saferoute/features/map/widgets/first_mile_layer.dart';

void main() {
  Future<void> pump(WidgetTester tester, FirstMile fm) => tester.pumpWidget(
        MaterialApp(
          home: FlutterMap(
            options: const MapOptions(
                initialCenter: LatLng(48.01, 8.0), initialZoom: 13),
            children: [FirstMileLayer(firstMile: fm)],
          ),
        ),
      );

  FirstMile mile({bool warn = false, double toLat = 48.02}) => FirstMile(
        from: const [8.0, 48.0],
        entry: [8.0, toLat],
        distanceKm: (toLat - 48.0) * 111,
        crossesZone: warn,
        entryInZone: false,
      );

  testWidgets('A10: gestrichelt und mit Hinweis „Kein Weg“', (tester) async {
    await pump(tester, mile());
    final polyline = tester
        .widget<PolylineLayer>(find.byType(PolylineLayer))
        .polylines
        .single;
    expect(polyline.pattern, FirstMileLayer.pattern);
    expect(polyline.pattern, isNot(const StrokePattern.solid()));
    expect(find.text(FirstMile.hint), findsOneWidget);
  });

  testWidgets('A11: durch eine Zone wird die Linie orange', (tester) async {
    await pump(tester, mile(warn: true));
    final polyline = tester
        .widget<PolylineLayer>(find.byType(PolylineLayer))
        .polylines
        .single;
    expect(polyline.color, const Color(0xFFFF6B35));
  });

  testWidgets('kurze Lücke: keine Linie', (tester) async {
    await pump(tester, mile(toLat: 48.0002));
    expect(find.byType(PolylineLayer), findsNothing);
    expect(find.text(FirstMile.hint), findsNothing);
  });
}
