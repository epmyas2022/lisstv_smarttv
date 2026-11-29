import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/core/network/pocketbase_client.dart';
import 'package:lisstv_smarttv/core/network/token_storage.dart';

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

final pocketBaseClientProvider = Provider<PocketBaseClient>(
  (ref) => PocketBaseClient(storage: ref.watch(tokenStorageProvider)),
);

final sessionExpiredControllerProvider = Provider<StreamController<void>>((ref) {
  final controller = StreamController<void>.broadcast();
  ref.onDispose(controller.close);
  return controller;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final pbClient = ref.watch(pocketBaseClientProvider);
  final expiredController = ref.watch(sessionExpiredControllerProvider);

  return ApiClient(
    tokenProvider: () => pbClient.token,
    refreshToken: pbClient.refreshAuth,
    onSessionExpired: () async {
      await pbClient.clearSession();
      if (!expiredController.isClosed) {
        expiredController.add(null);
      }
    },
  );
});
