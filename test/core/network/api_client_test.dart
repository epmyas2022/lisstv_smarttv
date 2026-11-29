import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Map<String, dynamic> data, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('ApiClient', () {
    test('attaches Authorization Bearer header when token is present', () async {
      final adapter = _StubAdapter(
        (options) async => _jsonBody({'ok': true}, 200),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://lisstv.isaacdev.site'))
        ..httpClientAdapter = adapter;

      final client = ApiClient(
        dio: dio,
        tokenProvider: () => 'pb-token-123',
        refreshToken: () async => false,
        onSessionExpired: () async {},
      );

      final result = await client.getJson('/api/v1/providers');
      expect(result['ok'], true);
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer pb-token-123',
      );
    });

    test('maps /api/v1 error payload codes to typed AppFailure', () async {
      final adapter = _StubAdapter(
        (options) async => _jsonBody({
          'error': {'code': 'STREAM_UNAVAILABLE', 'message': 'Sin fuentes'},
        }, 422),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://lisstv.isaacdev.site'))
        ..httpClientAdapter = adapter;

      final client = ApiClient(
        dio: dio,
        tokenProvider: () => 'tok',
        refreshToken: () async => false,
        onSessionExpired: () async {},
      );

      await expectLater(
        () => client.postJson('/api/v1/stream', body: {'link': '/pelicula/x'}),
        throwsA(
          isA<StreamUnavailableFailure>().having(
            (e) => e.message,
            'message',
            'Sin fuentes',
          ),
        ),
      );
    });

    test('retries once after successful authRefresh on 401', () async {
      var token = 'expired-token';
      var refreshCalls = 0;
      final adapter = _StubAdapter((options) async {
        if (options.headers['Authorization'] == 'Bearer expired-token') {
          return _jsonBody({
            'error': {'code': 'UNAUTHORIZED', 'message': 'Expirado'},
          }, 401);
        }
        return _jsonBody({'provider': 'megadede'}, 200);
      });
      final dio = Dio(BaseOptions(baseUrl: 'https://lisstv.isaacdev.site'))
        ..httpClientAdapter = adapter;

      final client = ApiClient(
        dio: dio,
        tokenProvider: () => token,
        refreshToken: () async {
          refreshCalls++;
          token = 'fresh-token';
          return true;
        },
        onSessionExpired: () async {},
      );

      final result = await client.getJson('/api/v1/catalog');
      expect(result['provider'], 'megadede');
      expect(refreshCalls, 1);
      expect(adapter.requests.length, 2);
      expect(adapter.requests.last.headers['Authorization'], 'Bearer fresh-token');
    });

    test('does not loop on second 401: clears session and throws AuthFailure', () async {
      var refreshCalls = 0;
      var expiredCalls = 0;
      final adapter = _StubAdapter(
        (options) async => _jsonBody({
          'error': {'code': 'UNAUTHORIZED', 'message': 'Inválido'},
        }, 401),
      );
      final dio = Dio(BaseOptions(baseUrl: 'https://lisstv.isaacdev.site'))
        ..httpClientAdapter = adapter;

      final client = ApiClient(
        dio: dio,
        tokenProvider: () => 'bad-token',
        refreshToken: () async {
          refreshCalls++;
          return true;
        },
        onSessionExpired: () async {
          expiredCalls++;
        },
      );

      await expectLater(
        () => client.getJson('/api/v1/providers'),
        throwsA(isA<AuthFailure>()),
      );
      expect(refreshCalls, 1);
      expect(expiredCalls, 1);
      expect(adapter.requests.length, 2);
    });
  });
}
