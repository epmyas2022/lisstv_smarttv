import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/network/token_storage.dart';
import 'package:pocketbase/pocketbase.dart';

class PocketBaseClient {
  PocketBaseClient({
    required this.storage,
    this.baseUrl = AppConfig.pocketBaseUrl,
  });

  final TokenStorage storage;
  final String baseUrl;
  PocketBase? _pb;

  PocketBase get pb {
    final instance = _pb;
    if (instance != null) return instance;
    throw StateError('PocketBaseClient.initialize() must be called before use');
  }

  bool get isInitialized => _pb != null;
  String? get token => _pb?.authStore.token.isNotEmpty == true
      ? _pb!.authStore.token
      : null;
  String? get userId => _pb?.authStore.record?.id;
  bool get isValid => _pb?.authStore.isValid ?? false;

  Future<void> initialize() async {
    if (_pb != null) return;
    final initial = await storage.readAuth();
    final store = AsyncAuthStore(
      save: (data) => storage.writeAuth(data),
      clear: () => storage.clear(),
      initial: initial,
    );
    _pb = PocketBase(baseUrl, authStore: store);
  }

  Future<bool> refreshAuth() async {
    await initialize();
    if (!isValid) return false;
    try {
      await pb.collection('users').authRefresh();
      return pb.authStore.isValid;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearSession() async {
    await initialize();
    pb.authStore.clear();
    await storage.clear();
  }
}
