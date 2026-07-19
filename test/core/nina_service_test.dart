import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:dio/dio.dart';
import 'package:saferoute/core/services/nina_service.dart';

class MockDio extends Mock implements Dio {}

Response<dynamic> _ok(dynamic data) => Response(
      data: data,
      statusCode: 200,
      requestOptions: RequestOptions(path: ''),
    );

void main() {
  late MockDio mockDio;
  late NinaService service;

  setUp(() {
    mockDio = MockDio();
    service = NinaService(dio: mockDio);
  });

  // Format wie warnung.bund.de/api31 (verifiziert 2026-07):
  // mapData.json ohne Polygone, Geometrie separat als GeoJSON.
  test('lädt Warnliste und Polygone in zwei Schritten', () async {
    when(() => mockDio.get(any(that: contains('mowas/mapData.json'))))
        .thenAnswer((_) async => _ok([
              {
                'id': 'mow.DE-BY-2026-001',
                'severity': 'Minor',
                'i18nTitle': {'de': 'Überflutung', 'en': 'Flooding'},
              }
            ]));
    when(() => mockDio.get(any(that: contains('mow.DE-BY-2026-001.geojson'))))
        .thenAnswer((_) async => _ok({
              'type': 'FeatureCollection',
              'features': [
                {
                  'type': 'Feature',
                  'geometry': {
                    'type': 'Polygon',
                    'coordinates': [
                      [
                        [8.0, 48.0],
                        [8.1, 48.0],
                        [8.1, 48.1],
                        [8.0, 48.0],
                      ]
                    ],
                  },
                  'properties': {'warnId': 'mow.DE-BY-2026-001'},
                }
              ],
            }));

    final zones = await service.fetchDangerZones();
    expect(zones, isNotNull);
    expect(zones!.length, 1);
    expect(zones.first.id, 'mow.DE-BY-2026-001#0');
    expect(zones.first.source, 'NINA');
    expect(zones.first.label, 'Überflutung');
    expect(zones.first.polygon.first, [8.0, 48.0]); // [lon, lat]
  });

  test('mehrere Gebiete einer Warnung bekommen eindeutige IDs', () async {
    when(() => mockDio.get(any(that: contains('mowas/mapData.json'))))
        .thenAnswer((_) async => _ok([
              {
                'id': 'mow.multi',
                'i18nTitle': {'de': 'Sturm'},
              }
            ]));
    when(() => mockDio.get(any(that: contains('mow.multi.geojson'))))
        .thenAnswer((_) async => _ok({
              'features': [
                {
                  'geometry': {
                    'type': 'MultiPolygon',
                    'coordinates': [
                      [
                        [
                          [8.0, 48.0],
                          [8.1, 48.0],
                          [8.1, 48.1],
                        ]
                      ],
                      [
                        [
                          [9.0, 49.0],
                          [9.1, 49.0],
                          [9.1, 49.1],
                        ]
                      ],
                    ],
                  },
                }
              ],
            }));

    final zones = await service.fetchDangerZones();
    expect(zones!.length, 2);
    expect(zones.map((z) => z.id).toSet().length, 2);
  });

  test('gibt null zurück wenn die Warnliste nicht erreichbar ist', () async {
    when(() => mockDio.get(any())).thenThrow(
      DioException(
        requestOptions: RequestOptions(path: ''),
        type: DioExceptionType.connectionError,
      ),
    );
    expect(await service.fetchDangerZones(), isNull);
  });

  test('überspringt Warnungen ohne erreichbare Geometrie', () async {
    when(() => mockDio.get(any(that: contains('mowas/mapData.json'))))
        .thenAnswer((_) async => _ok([
              {
                'id': 'mow.broken',
                'i18nTitle': {'de': 'Test'},
              }
            ]));
    when(() => mockDio.get(any(that: contains('mow.broken.geojson'))))
        .thenThrow(DioException(
      requestOptions: RequestOptions(path: ''),
      type: DioExceptionType.badResponse,
    ));

    final zones = await service.fetchDangerZones();
    expect(zones, isNotNull); // Liste erreichbar → kein null
    expect(zones, isEmpty);
  });
}
