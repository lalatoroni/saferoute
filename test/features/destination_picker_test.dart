import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/services/border_service.dart';
import 'package:saferoute/features/map/widgets/destination_picker.dart';

void main() {
  BorderCrossing crossing(String name, String country, double km) =>
      BorderCrossing(
        country: country,
        lon: 10,
        lat: 50,
        name: name,
        distanceKm: km,
      );

  final options = [
    for (var i = 0; i < 10; i++) crossing('Übergang $i', 'AT', 10.0 + i),
  ];

  Future<BorderCrossing?> pumpPicker(WidgetTester tester) async {
    BorderCrossing? picked;
    // Hoch genug, damit alle Einträge gebaut werden.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DestinationPicker(
          options: options,
          selected: options.first,
          onSelected: (c) => picked = c,
        ),
      ),
    ));
    await tester.tap(find.text('Übergang 2'));
    return picked;
  }

  testWidgets('A9: zeigt den Hinweis auf geschlossene Übergänge',
      (tester) async {
    await pumpPicker(tester);
    expect(find.text(DestinationPicker.closedHint), findsOneWidget);
  });

  testWidgets('A9: Auswahl gibt den gewählten Übergang zurück',
      (tester) async {
    final picked = await pumpPicker(tester);
    expect(picked?.name, 'Übergang 2');
  });

  testWidgets('A9: höchstens maxOptions Einträge, aktuelles Ziel markiert',
      (tester) async {
    await pumpPicker(tester);
    expect(find.byType(ListTile), findsNWidgets(DestinationPicker.maxOptions));
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('Österreich · 10 km Luftlinie'), findsOneWidget);
  });
}
