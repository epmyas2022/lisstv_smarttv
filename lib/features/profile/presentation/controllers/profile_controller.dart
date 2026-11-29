import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/profile/data/pocketbase_profile_repository.dart';
import 'package:lisstv_smarttv/features/profile/domain/entities/avatar_item.dart';
import 'package:lisstv_smarttv/features/profile/domain/repositories/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => PocketBaseProfileRepository(ref.watch(pocketBaseClientProvider)),
);

final avatarsProvider = FutureProvider<List<AvatarItem>>((ref) {
  return ref.watch(profileRepositoryProvider).fetchPredefinedAvatars();
});

final profileActionsProvider = Provider<ProfileActions>(
  (ref) => ProfileActions(ref),
);

class ProfileActions {
  ProfileActions(this._ref);

  final Ref _ref;

  Future<void> selectAvatar(String url) async {
    final updatedUser =
        await _ref.read(profileRepositoryProvider).updateAvatarFromUrl(url);
    _ref.read(authControllerProvider.notifier).updateUser(updatedUser);
  }
}
