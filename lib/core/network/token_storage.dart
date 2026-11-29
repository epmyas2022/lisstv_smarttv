import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class TokenStorage {
  Future<String?> readAuth();
  Future<void> writeAuth(String raw);
  Future<void> clear();
}

class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const _authKey = 'pb_auth_store';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> readAuth() => _storage.read(key: _authKey);

  @override
  Future<void> writeAuth(String raw) =>
      _storage.write(key: _authKey, value: raw);

  @override
  Future<void> clear() => _storage.delete(key: _authKey);
}
