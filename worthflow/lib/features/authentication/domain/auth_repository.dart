import 'auth_models.dart';

abstract class AuthRepository {
  Future<bool> hasStoredToken();

  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });

  Future<UserProfile> signInWithAccessToken(String accessToken);

  Future<UserProfile> fetchCurrentUser();

  Future<void> logout();
}
