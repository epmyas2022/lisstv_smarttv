import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/auth/data/pocketbase_auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => PocketBaseAuthRepository(ref.watch(pocketBaseClientProvider)),
);

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthUser?>(AuthController.new);

class AuthController extends AsyncNotifier<AuthUser?> {
  StreamSubscription<void>? _expiredSub;

  @override
  Future<AuthUser?> build() async {
    _expiredSub?.cancel();
    _expiredSub = ref
        .read(sessionExpiredControllerProvider)
        .stream
        .listen((_) => state = const AsyncData(null));
    ref.onDispose(() => _expiredSub?.cancel());

    return ref.read(authRepositoryProvider).restoreSession();
  }

  Future<void> login(String email, String password) async {
    final user = await ref.read(authRepositoryProvider).login(email, password);
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  void updateUser(AuthUser updated) {
    state = AsyncData(updated);
  }
}
