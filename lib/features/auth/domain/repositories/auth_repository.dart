import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';

abstract class AuthRepository {
  Future<AuthUser?> restoreSession();
  Future<AuthUser> login(String email, String password);
  Future<void> logout();
}
