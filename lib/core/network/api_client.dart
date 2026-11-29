import 'package:dio/dio.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';

typedef TokenProvider = String? Function();
typedef RefreshTokenCallback = Future<bool> Function();
typedef SessionExpiredCallback = Future<void> Function();

class ApiClient {
  ApiClient({
    Dio? dio,
    required this.tokenProvider,
    required this.refreshToken,
    required this.onSessionExpired,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: AppConfig.apiBaseUrl,
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 60),
                headers: const {'Accept': 'application/json'},
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = tokenProvider();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          final status = err.response?.statusCode;
          final alreadyRetried = err.requestOptions.extra['retried'] == true;

          if (status == 401 && !alreadyRetried) {
            final refreshed = await refreshToken();
            if (refreshed) {
              final nextToken = tokenProvider();
              final retryOptions = err.requestOptions
                ..extra['retried'] = true
                ..headers['Authorization'] =
                    nextToken != null ? 'Bearer $nextToken' : null;
              try {
                final response = await _dio.fetch<dynamic>(retryOptions);
                return handler.resolve(response);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
            await onSessionExpired();
          } else if (status == 401) {
            await onSessionExpired();
          }

          handler.next(err);
        },
      ),
    );
  }

  final Dio _dio;
  final TokenProvider tokenProvider;
  final RefreshTokenCallback refreshToken;
  final SessionExpiredCallback onSessionExpired;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response = await _dio.get<dynamic>(path, queryParameters: query);
      return _ensureJsonMap(response.data);
    } on DioException catch (err) {
      throw _mapDioError(err);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    required Map<String, dynamic> body,
  }) async {
    try {
      final response = await _dio.post<dynamic>(path, data: body);
      return _ensureJsonMap(response.data);
    } on DioException catch (err) {
      throw _mapDioError(err);
    }
  }

  Map<String, dynamic> _ensureJsonMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    throw const UnknownFailure('Respuesta inesperada del servidor');
  }

  AppFailure _mapDioError(DioException err) {
    final status = err.response?.statusCode;
    final data = err.response?.data;
    String? code;
    String? message;

    if (data is Map<String, dynamic>) {
      final errorObj = data['error'];
      if (errorObj is Map<String, dynamic>) {
        code = errorObj['code'] as String?;
        message = errorObj['message'] as String?;
      }
    }

    final fallbackMessage =
        message ?? err.message ?? 'Error de conexión con Liss TV';

    if (status == 401 || code == 'UNAUTHORIZED') {
      return AuthFailure(fallbackMessage);
    }
    if (status == 404 || code == 'NOT_FOUND') {
      return NotFoundFailure(fallbackMessage);
    }
    if (status == 422 || code == 'STREAM_UNAVAILABLE') {
      return StreamUnavailableFailure(fallbackMessage);
    }
    if (code == 'UPSTREAM_ERROR' ||
        err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError) {
      return NetworkFailure(fallbackMessage);
    }
    return UnknownFailure(fallbackMessage);
  }
}
