import 'package:dio/dio.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/token_storage.dart';
import '../domain/auth_models.dart';
import '../domain/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({
    required this.dio,
    required this.tokenStorage,
    required this.config,
    Dio? supabaseDio,
  }) : _supabaseDio = supabaseDio ?? Dio();

  final Dio dio;
  final TokenStorage tokenStorage;
  final AppConfig config;
  final Dio _supabaseDio;

  @override
  Future<bool> hasStoredToken() async {
    final token = await tokenStorage.readAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (!config.hasSupabaseConfig) {
      throw const ApiException(
        code: 'AUTH_NOT_CONFIGURED',
        message:
            'SUPABASE_URL and SUPABASE_ANON_KEY must be provided via --dart-define.',
      );
    }

    try {
      final response = await _supabaseDio.post<Map<String, dynamic>>(
        '${config.supabaseUrl}/auth/v1/token?grant_type=password',
        data: {'email': email.trim(), 'password': password},
        options: Options(
          headers: {
            'apikey': config.supabaseAnonKey,
            'Content-Type': 'application/json',
          },
        ),
      );

      final body = response.data;
      final accessToken = body?['access_token'] as String?;
      final refreshToken = body?['refresh_token'] as String?;
      if (accessToken == null || accessToken.isEmpty) {
        throw const ApiException(
          code: 'INVALID_TOKEN',
          message: 'Supabase did not return an access token.',
        );
      }

      await tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );

      return fetchCurrentUser();
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<UserProfile> signInWithAccessToken(String accessToken) async {
    await tokenStorage.saveTokens(accessToken: accessToken.trim());
    try {
      return await fetchCurrentUser();
    } catch (_) {
      await tokenStorage.clearTokens();
      rethrow;
    }
  }

  @override
  Future<UserProfile> fetchCurrentUser() async {
    try {
      final response = await dio.get<dynamic>('/auth/me');
      final data = unwrapApiResponse(response) as Map<String, dynamic>;
      return UserProfile.fromJson(data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await dio.post<dynamic>('/auth/logout');
    } on DioException {
      // Clear local session regardless of network state (offline-first).
    } finally {
      await tokenStorage.clearTokens();
    }
  }
}
