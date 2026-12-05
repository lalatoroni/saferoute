import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:saferoute/core/models/warning_source.dart';
import 'package:saferoute/core/services/warning_service.dart';

class MockDio extends Mock implements Dio {}

void main() {
  late MockDio dio;

  setUp(() => dio = MockDio());

  Response<dynamic> ok(dynamic data) => Response(
        data: data,
        statusCode: 200,
        requestOptions: RequestOptions(path: ''),
      );

  DioException offline() => DioException(
        requestOptions: RequestOptions(path: ''),
        type: DioExceptionType.connectionError,
      );

  List<dynamic> mapData(String id, {String severity = 'Severe'}) => [
        {
          'id': id,
          'severity': severity,
          'i18nTitle': {'de': 'Warnung $id'},
        }
      ];

  Map<String, dynamic> geoJson(List<List<double>> ring) => {
        'type': 'FeatureCollection',
        'features': [
          {
            'geometry': {
              'type': 'Polygon',
              'coordinates': [ring],
            }
          }
        ],
      };

  final ring = [
    [8.0, 48.0],
    [8.1, 48.0],
    [8.1, 48.1],
    [8.0, 48.0],
  ];

  test('zieht Warnungen aus mehreren amtlichen Feeds zusammen', () async {
    when(() => dio.get(any())).thenAnswer((invocation) async {
      final url = invocation.positionalArguments.first as String;
      if (url.endsWith('mowas/mapData.json')) return ok(mapData('m-1'));
      if (url.endsWith('katwarn/mapData.json')) return ok(mapData('k-1'));
      return ok(geoJson(ring));
    });

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas, WarningSource.katwarn],
    ).fetchDangerZones();

    expect(result, isNotNull);
    expect(result!.zones.length, 2);
    expect(
      result.zones.map((z) => z.source),
      containsAll(<String>['MoWaS', 'KATWARN']),
    );
    expect(result.isComplete, isTrue);
    expect(result.failedSources, isEmpty);
  });

  test('vergibt IDs pro Quelle, damit sich Feeds nicht überschreiben',
      () async {
    when(() => dio.get(any())).thenAnswer((invocation) async {
      final url = invocation.positionalArguments.first as String;
      // Beide Feeds melden dieselbe Warn-ID.
      if (url.endsWith('mapData.json')) return ok(mapData('gleiche-id'));
      return ok(geoJson(ring));
    });

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas, WarningSource.dwd],
    ).fetchDangerZones();

    final ids = result!.zones.map((z) => z.id).toSet();
    expect(ids.length, 2, reason: 'IDs müssen quellen-eindeutig sein');
    expect(ids, contains('mowas:gleiche-id#0'));
    expect(ids, contains('dwd:gleiche-id#0'));
  });

  test('meldet Teilausfälle, statt sie zu verschweigen', () async {
    when(() => dio.get(any())).thenAnswer((invocation) async {
      final url = invocation.positionalArguments.first as String;
      if (url.endsWith('dwd/mapData.json')) throw offline();
      if (url.endsWith('mapData.json')) return ok(mapData('m-1'));
      return ok(geoJson(ring));
    });

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas, WarningSource.dwd],
    ).fetchDangerZones();

    expect(result, isNotNull);
    expect(result!.zones.length, 1);
    expect(result.failedSources, [WarningSource.dwd]);
    expect(result.isComplete, isFalse);
  });

  test('gibt null zurück, wenn keine einzige Quelle erreichbar ist', () async {
    when(() => dio.get(any())).thenThrow(offline());

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas, WarningSource.katwarn],
    ).fetchDangerZones();

    expect(result, isNull, reason: 'Aufrufer muss den Cache behalten können');
  });

  test('leere Feeds sind erreichbar, aber ohne Warnungen', () async {
    when(() => dio.get(any())).thenAnswer((_) async => ok(<dynamic>[]));

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas],
    ).fetchDangerZones();

    expect(result, isNotNull);
    expect(result!.zones, isEmpty);
    expect(result.reachedSources, [WarningSource.mowas]);
  });

  test('übernimmt den Schweregrad und sperrt nur schwere Lagen', () async {
    when(() => dio.get(any())).thenAnswer((invocation) async {
      final url = invocation.positionalArguments.first as String;
      if (url.endsWith('mowas/mapData.json')) {
        return ok(mapData('schwer', severity: 'Extreme'));
      }
      if (url.endsWith('dwd/mapData.json')) {
        return ok(mapData('leicht', severity: 'Minor'));
      }
      return ok(geoJson(ring));
    });

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas, WarningSource.dwd],
    ).fetchDangerZones();

    final blocking = result!.zones.where((z) => z.blocksRouting).toList();
    expect(blocking.length, 1);
    expect(blocking.first.severity, WarningSeverity.extreme);
    expect(
      result.zones.firstWhere((z) => z.source == 'DWD').blocksRouting,
      isFalse,
      reason: 'Eine Minor-Warnung darf keine Straße sperren',
    );
  });

  test('überspringt Warnungen ohne verwertbare Geometrie', () async {
    when(() => dio.get(any())).thenAnswer((invocation) async {
      final url = invocation.positionalArguments.first as String;
      if (url.endsWith('mapData.json')) return ok(mapData('m-1'));
      // Zu wenige Punkte für ein Polygon.
      return ok(geoJson([
        [8.0, 48.0],
        [8.1, 48.0],
      ]));
    });

    final result = await WarningService(
      dio: dio,
      sources: const [WarningSource.mowas],
    ).fetchDangerZones();

    expect(result!.zones, isEmpty);
    expect(result.reachedSources, [WarningSource.mowas]);
  });


  group('GUARDRAILS E6 – Schema-Prüfung der Feeds', () {
    test('HTML statt JSON gilt als Ausfall, nicht als „keine Warnungen"',
        () async {
      when(() => dio.get(any())).thenAnswer((invocation) async {
        final url = invocation.positionalArguments.first as String;
        if (url.endsWith('dwd/mapData.json')) {
          return ok('<html>Wartungsarbeiten</html>');
        }
        if (url.endsWith('mapData.json')) return ok(mapData('m-1'));
        return ok(geoJson(ring));
      });

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas, WarningSource.dwd],
      ).fetchDangerZones();

      expect(result!.failedSources, [WarningSource.dwd]);
      expect(result.reachedSources, [WarningSource.mowas]);
      expect(result.zones.length, 1);
    });

    test('nur kaputte Antworten: null, damit der Cache erhalten bleibt',
        () async {
      when(() => dio.get(any()))
          .thenAnswer((_) async => ok({'unerwartet': true}));

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas],
      ).fetchDangerZones();

      expect(result, isNull);
    });

    test('Eintrag ohne ID macht die Quelle ungültig', () async {
      when(() => dio.get(any())).thenAnswer((_) async => ok([
            {'severity': 'Severe', 'i18nTitle': {'de': 'ohne ID'}},
          ]));

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas],
      ).fetchDangerZones();

      expect(result, isNull);
    });

    test('Eintrag, der kein Objekt ist, bringt den Sync nicht zum Absturz',
        () async {
      when(() => dio.get(any())).thenAnswer((invocation) async {
        final url = invocation.positionalArguments.first as String;
        if (url.endsWith('katwarn/mapData.json')) return ok(['kaputt', 42]);
        if (url.endsWith('mapData.json')) return ok(mapData('m-1'));
        return ok(geoJson(ring));
      });

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas, WarningSource.katwarn],
      ).fetchDangerZones();

      expect(result!.failedSources, [WarningSource.katwarn]);
      expect(result.zones.length, 1);
    });

    test('Polygon mit falschem Format: Zonen bleiben, Quelle unvollständig',
        () async {
      when(() => dio.get(any())).thenAnswer((invocation) async {
        final url = invocation.positionalArguments.first as String;
        if (url.endsWith('mowas/mapData.json')) {
          return ok([
            ...mapData('gut'),
            ...mapData('kaputt'),
          ]);
        }
        if (url.endsWith('kaputt.geojson')) return ok({'type': 'Feature'});
        return ok(geoJson(ring));
      });

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas],
      ).fetchDangerZones();

      expect(result, isNotNull);
      expect(result!.zones.single.id, 'mowas:gut#0');
      expect(result.failedSources, [WarningSource.mowas]);
      expect(result.isComplete, isFalse);
    });

    test('nicht erreichbares Polygon zählt ebenfalls als unvollständig',
        () async {
      when(() => dio.get(any())).thenAnswer((invocation) async {
        final url = invocation.positionalArguments.first as String;
        if (url.endsWith('mapData.json')) return ok(mapData('m-1'));
        throw offline();
      });

      final result = await WarningService(
        dio: dio,
        sources: const [WarningSource.mowas],
      ).fetchDangerZones();

      expect(result!.zones, isEmpty);
      expect(result.failedSources, [WarningSource.mowas]);
    });
  });
}
