import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:saferoute/core/services/routing_service.dart';

class _FakeDio extends Fake implements Dio {
  final Map<String, dynamic>? _responseData;
  final bool _shouldThrow;
  Object? lastRequestData;

  _FakeDio({Map<String, dynamic>? responseData, bool shouldThrow = false})
      : _responseData = responseData,
        _shouldThrow = shouldThrow;

  @override
  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
    ProgressCallback? onReceiveProgress,
  }) async {
    lastRequestData = data;
    if (_shouldThrow) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    return Response<T>(
      data: _responseData as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }
}

Map<String, dynamic> _tripResponse() => {
      'trip': {
        'summary': {'length': 247.3, 'time': 12000},
        'legs': [
          {'shape': ''}
        ]
      }
    };

void main() {
  test('gibt RouteResult zurück bei erfolgreichem Valhalla-Response', () async {
    final fakeDio = _FakeDio(responseData: _tripResponse());
    final service = RoutingService(dio: fakeDio);

    final result = await service.route(
      fromLon: 11.58, fromLat: 48.13,
      toLon: 12.85, toLat: 47.67,
    );

    expect(result, isNotNull);
    expect(result!.distanceKm, closeTo(247.3, 0.1));
    expect(result.durationMinutes, 200); // 12000s / 60
  });

  test('gibt null zurück bei Routing-Fehler', () async {
    final fakeDio = _FakeDio(shouldThrow: true);
    final service = RoutingService(dio: fakeDio);

    final result = await service.route(
      fromLon: 11.58, fromLat: 48.13,
      toLon: 12.85, toLat: 47.67,
    );
    expect(result, isNull);
  });

  test('übergibt Gefahrenzonen als geschlossene exclude_polygons', () async {
    final fakeDio = _FakeDio(responseData: _tripResponse());
    final service = RoutingService(dio: fakeDio);

    await service.route(
      fromLon: 11.58, fromLat: 48.13,
      toLon: 12.85, toLat: 47.67,
      excludePolygons: [
        [
          [8.0, 48.0],
          [8.1, 48.0],
          [8.1, 48.1],
        ]
      ],
    );

    final body = fakeDio.lastRequestData as Map;
    expect(body['exclude_polygons'], [
      [
        [8.0, 48.0],
        [8.1, 48.0],
        [8.1, 48.1],
        [8.0, 48.0], // Ring wurde geschlossen
      ]
    ]);
  });

  test('sendet kein exclude_polygons ohne Zonen und filtert degenerierte Ringe',
      () async {
    final fakeDio = _FakeDio(responseData: _tripResponse());
    final service = RoutingService(dio: fakeDio);

    await service.route(
      fromLon: 11.58, fromLat: 48.13,
      toLon: 12.85, toLat: 47.67,
      excludePolygons: [
        [
          [8.0, 48.0],
          [8.1, 48.0],
        ] // nur 2 Punkte → kein gültiges Polygon
      ],
    );

    final body = fakeDio.lastRequestData as Map;
    expect(body.containsKey('exclude_polygons'), isFalse);
  });
}
