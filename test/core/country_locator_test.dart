import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/services/country_locator.dart';

void main() {
  const locator = CountryLocator();

  final cases = <String, (double, double, String?)>{
    'München': (11.5820, 48.1351, 'DE'),
    'Hamburg': (10.0000, 53.5500, 'DE'),
    'Konstanz': (9.1750, 47.6600, 'DE'),
    'Wien': (16.3738, 48.2082, 'AT'),
    'Innsbruck': (11.3928, 47.2692, 'AT'),
    'Salzburg': (13.0550, 47.8095, 'AT'),
    'Zürich': (8.5417, 47.3769, 'CH'),
    'Basel': (7.5886, 47.5596, 'CH'),
    'Genf': (6.1432, 46.2044, 'CH'),
    'Büsingen (deutsche Exklave in der Schweiz)': (8.6900, 47.6970, 'DE'),
    'Paris': (2.3522, 48.8566, null),
    'Mailand': (9.1900, 45.4642, null),
    'Prag': (14.4378, 50.0755, null),
  };

  for (final entry in cases.entries) {
    final (lon, lat, expected) = entry.value;
    test('${entry.key} liegt in ${expected ?? 'keinem DACH-Land'}', () {
      expect(locator.countryAt(lon: lon, lat: lat), expected);
    });
  }
}
