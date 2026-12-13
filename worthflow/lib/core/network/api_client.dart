import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import 'api_exception.dart';
import 'token_storage.dart';

final appConfigProvider = Provider<AppConfig>((ref) {
  return AppConfig.fromEnvironment();
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigProvider);
  final tokenStorage = ref.watch(tokenStorageProvider);

  final dio = Dio(
    BaseOptions(
      baseUrl: config.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ),
  );

  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await tokenStorage.readAccessToken();
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ),
  );

  return dio;
});

/// Extracts `data` from the backend standard envelope:
/// `{ "success": true, "data": ..., "message": null }`
dynamic unwrapApiResponse(Response<dynamic> response) {
  final body = response.data;
  if (body is Map<String, dynamic>) {
    if (body['success'] == true) {
      return body['data'];
    }
    final error = body['error'];
    if (error is Map<String, dynamic>) {
      throw ApiException(
        code: (error['code'] as String?) ?? 'API_ERROR',
        message: (error['message'] as String?) ?? 'Request failed.',
        statusCode: response.statusCode,
      );
    }
  }
  throw ApiException(
    code: 'INVALID_RESPONSE',
    message: 'Unexpected response format from server.',
    statusCode: response.statusCode,
  );
}

ApiException mapDioException(DioException error) {
  final data = error.response?.data;
  if (data is Map<String, dynamic>) {
    final errObj = data['error'];
    if (errObj is Map<String, dynamic>) {
      return ApiException(
        code: (errObj['code'] as String?) ?? 'HTTP_ERROR',
        message: (errObj['message'] as String?) ?? 'Request failed.',
        statusCode: error.response?.statusCode,
      );
    }
    final msg = data['error_description'] ?? data['msg'] ?? data['message'];
    if (msg is String && msg.isNotEmpty) {
      return ApiException(
        code: 'AUTH_ERROR',
        message: msg,
        statusCode: error.response?.statusCode,
      );
    }
  }
  return ApiException(
    code: 'NETWORK_ERROR',
    message: error.message ?? 'Unable to connect to server.',
    statusCode: error.response?.statusCode,
  );
}
