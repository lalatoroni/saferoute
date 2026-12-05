import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/data/dach_borders.dart';
import 'package:saferoute/core/services/border_service.dart';

void main() {
  final service = BorderService();

  test('findet AT als nächste Grenze von München aus', () {
    // München: 11.5820, 48.1351
    final result = service.nearestCrossing(lon: 11.5820, lat: 48.1351);
    expect(result.country, 'AT'); // Kufstein ist näher als Basel
  });

  test('findet DK als nächste Grenze von Hamburg aus', () {
    // Hamburg: 10.0, 53.55
    final result = service.nearestCrossing(lon: 10.0, lat: 53.55);
    expect(result.country, 'DK');
  });

  test('findet FR oder CH von Freiburg aus', () {
    // Freiburg: 7.85, 47.99
    final result = service.nearestCrossing(lon: 7.85, lat: 47.99);
    expect(['FR', 'CH'], contains(result.country));
  });

  group('GUARDRAILS A9 – Zielauswahl', () {
    test('rankedCrossings liefert alle Übergänge, nächster zuerst', () {
      final ranked = service.rankedCrossings(lon: 11.5820, lat: 48.1351);
      final total = dachBorderCrossings.values
          .fold<int>(0, (sum, list) => sum + list.length);
      expect(ranked.length, total);
      for (var i = 1; i < ranked.length; i++) {
        expect(ranked[i].distanceKm, greaterThanOrEqualTo(ranked[i - 1].distanceKm));
      }
      expect(ranked.first.name,
          service.nearestCrossing(lon: 11.5820, lat: 48.1351).name);
    });
  });

  group('Datenqualität der Grenzübergänge', () {
    final all = [
      for (final entry in dachBorderCrossings.entries)
        for (final c in entry.value) (entry.key, c),
    ];

    test('jedes Land hat einen Anzeigenamen', () {
      for (final country in dachBorderCrossings.keys) {
        expect(countryNames[country], isNotNull, reason: country);
      }
    });

    test('Namen sind eindeutig', () {
      final names = all.map((e) => e.$2[2] as String).toList();
      expect(names.toSet().length, names.length);
    });

    test('alle Punkte liegen im Grenzraum Deutschlands', () {
      for (final (country, c) in all) {
        final lon = c[0] as double;
        final lat = c[1] as double;
        expect(lon, inInclusiveRange(5.8, 15.1), reason: '$country ${c[2]}');
        expect(lat, inInclusiveRange(47.2, 55.1), reason: '$country ${c[2]}');
      }
    });

    test('jedes Nachbarland hat mindestens einen Übergang', () {
      expect(
        dachBorderCrossings.keys,
        containsAll(['CH', 'AT', 'FR', 'LU', 'BE', 'NL', 'DK', 'PL', 'CZ']),
      );
    });
  });
}
