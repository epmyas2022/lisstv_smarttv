import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/core/network/pocketbase_client.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:pocketbase/pocketbase.dart';

class PocketBaseAuthRepository implements AuthRepository {
  PocketBaseAuthRepository(this._client);

  final PocketBaseClient _client;

  @override
  Future<AuthUser?> restoreSession() async {
    await _client.initialize();
    if (!_client.isValid) return null;

    try {
      final refreshed = await _client.pb.collection('users').authRefresh();
      return _mapRecord(refreshed.record);
    } catch (_) {
      await _client.clearSession();
      return null;
    }
  }

  @override
  Future<AuthUser> login(String email, String password) async {
    await _client.initialize();
    try {
      final authData = await _client.pb
          .collection('users')
          .authWithPassword(email.trim(), password);
      return _mapRecord(authData.record);
    } on ClientException catch (err) {
      if (err.statusCode == 400) {
        throw const AuthFailure('Correo o contraseña incorrectos');
      }
      throw const NetworkFailure(
        'Error de servidor, por favor intente nuevamente más tarde',
      );
    } catch (_) {
      throw const NetworkFailure('No se pudo conectar con PocketBase');
    }
  }

  @override
  Future<void> logout() => _client.clearSession();

  AuthUser _mapRecord(RecordModel record) {
    final avatarFile = record.getStringValue('avatar');
    final avatarUrl = avatarFile.isNotEmpty
        ? _client.pb.files.getUrl(record, avatarFile).toString()
        : null;
    return AuthUser(
      id: record.id,
      email: record.getStringValue('email'),
      name: record.getStringValue('name').isNotEmpty
          ? record.getStringValue('name')
          : record.getStringValue('email').split('@').first,
      avatarUrl: avatarUrl,
    );
  }
}
