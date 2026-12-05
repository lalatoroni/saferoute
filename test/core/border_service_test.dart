import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/data/dach_borders.dart';
import 'package:saferoute/core/services/border_service.dart';

void main() {
  const service = BorderService();

  test('findet AT als nächste Grenze von München aus', () {
    final result = service.nearestCrossing(lon: 11.5820, lat: 48.1351);
    expect(result.from, 'DE');
    expect(result.country, 'AT');
  });

  test('findet DK als nächste Grenze von Hamburg aus', () {
    final result = service.nearestCrossing(lon: 10.0, lat: 53.55);
    expect(result.country, 'DK');
  });

  test('findet FR oder CH von Freiburg aus', () {
    final result = service.nearestCrossing(lon: 7.85, lat: 47.99);
    expect(['FR', 'CH'], contains(result.country));
  });

  group('Perspektive AT/CH', () {
    test('aus Wien geht es aus Österreich hinaus, nicht hinein', () {
      final ranked = service.rankedCrossings(lon: 16.3738, lat: 48.2082);
      expect(ranked, isNotEmpty);
      expect(ranked.every((c) => c.from == 'AT'), isTrue);
      expect(['SK', 'HU', 'CZ'], contains(ranked.first.country));
    });

    test('aus Zürich: Übergänge aus der Schweiz', () {
      final ranked = service.rankedCrossings(lon: 8.5417, lat: 47.3769);
      expect(ranked.every((c) => c.from == 'CH'), isTrue);
      expect(ranked.first.country, 'DE');
    });

    test('aus Innsbruck: Brenner oder Deutschland als nächstes Ziel', () {
      final first = service.nearestCrossing(lon: 11.3928, lat: 47.2692);
      expect(first.from, 'AT');
      expect(['IT', 'DE'], contains(first.country));
    });

    test('fromCountry überschreibt die automatische Bestimmung', () {
      final ranked = service.rankedCrossings(
        lon: 11.5820,
        lat: 48.1351,
        fromCountry: 'AT',
      );
      expect(ranked.every((c) => c.from == 'AT'), isTrue);
    });

    test('außerhalb der drei Länder gilt das Land des nächsten Übergangs', () {
      // Bodensee, Seemitte (keinem Staat eindeutig zugeordnet)
      final ranked = service.rankedCrossings(lon: 9.40, lat: 47.60);
      expect(ranked, isNotEmpty);
      expect(ranked.map((c) => c.from).toSet().length, 1);
    });
  });

  group('GUARDRAILS A9 – Zielauswahl', () {
    test('rankedCrossings sortiert nach Luftlinie, nächster zuerst', () {
      final ranked = service.rankedCrossings(lon: 11.5820, lat: 48.1351);
      final fromDe = borderPoints.where((p) => p.from == 'DE').length;
      expect(ranked.length, fromDe);
      for (var i = 1; i < ranked.length; i++) {
        expect(ranked[i].distanceKm,
            greaterThanOrEqualTo(ranked[i - 1].distanceKm));
      }
    });
  });

  group('Datenqualität der Grenzübergänge', () {
    test('jedes Land hat einen Anzeigenamen', () {
      for (final p in borderPoints) {
        expect(countryNames[p.from], isNotNull, reason: p.from);
        expect(countryNames[p.to], isNotNull, reason: p.to);
      }
    });

    test('Namen sind je Perspektive eindeutig', () {
      final keys = borderPoints.map((p) => '${p.from}:${p.name}').toList();
      expect(keys.toSet().length, keys.length);
    });

    test('kein Übergang führt ins eigene Land', () {
      for (final p in borderPoints) {
        expect(p.from, isNot(p.to), reason: p.name);
      }
    });

    test('alle Punkte liegen im Grenzraum von DACH', () {
      for (final p in borderPoints) {
        expect(p.lon, inInclusiveRange(5.8, 17.3), reason: p.name);
        expect(p.lat, inInclusiveRange(45.7, 55.1), reason: p.name);
      }
    });

    test('Deutschland hat Übergänge in alle 9 Nachbarländer', () {
      final targets =
          borderPoints.where((p) => p.from == 'DE').map((p) => p.to).toSet();
      expect(targets,
          containsAll(['CH', 'AT', 'FR', 'LU', 'BE', 'NL', 'DK', 'PL', 'CZ']));
    });

    test('Österreich und die Schweiz haben eigene Übergänge', () {
      final fromAt =
          borderPoints.where((p) => p.from == 'AT').map((p) => p.to).toSet();
      final fromCh =
          borderPoints.where((p) => p.from == 'CH').map((p) => p.to).toSet();
      expect(fromAt, containsAll(['DE', 'CH', 'IT', 'SI', 'HU', 'SK', 'CZ']));
      expect(fromCh, containsAll(['DE', 'FR', 'IT', 'AT']));
    });
  });
}
