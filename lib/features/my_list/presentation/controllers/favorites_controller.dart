import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/my_list/data/pocketbase_favorites_repository.dart';
import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';
import 'package:lisstv_smarttv/features/my_list/domain/repositories/favorites_repository.dart';

final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => PocketBaseFavoritesRepository(ref.watch(pocketBaseClientProvider)),
);

final favoritesControllerProvider =
    AsyncNotifierProvider<FavoritesController, List<FavoriteItem>>(
      FavoritesController.new,
    );

class FavoritesController extends AsyncNotifier<List<FavoriteItem>> {
  @override
  Future<List<FavoriteItem>> build() async {
    final userId = ref.watch(
      authControllerProvider.select((a) => a.valueOrNull?.id),
    );
    if (userId == null) return const [];
    return ref.read(favoritesRepositoryProvider).fetchAll();
  }

  bool isFavorite(String link) {
    final normalized = MediaFormatters.normalizeLink(link);
    final items = state.valueOrNull ?? const [];
    return items.any((f) => f.normalizedLink == normalized);
  }

  Future<bool> toggleFavorite(FavoriteItem item) async {
    final current = state.valueOrNull ?? const [];
    final normalized = item.normalizedLink;
    final exists = current.any((f) => f.normalizedLink == normalized);

    final updated = exists
        ? current.where((f) => f.normalizedLink != normalized).toList()
        : [item, ...current.where((f) => f.normalizedLink != normalized)];

    state = AsyncData(updated);
    await ref.read(favoritesRepositoryProvider).saveAll(updated);
    return !exists;
  }

  Future<void> removeFavorite(String link) async {
    final normalized = MediaFormatters.normalizeLink(link);
    final current = state.valueOrNull ?? const [];
    final updated = current
        .where((f) => f.normalizedLink != normalized)
        .toList();
    state = AsyncData(updated);
    await ref.read(favoritesRepositoryProvider).saveAll(updated);
  }
}
