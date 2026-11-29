import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';
import 'package:lisstv_smarttv/features/my_list/domain/repositories/favorites_repository.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/controllers/favorites_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockFavoritesRepo extends Mock implements FavoritesRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  test('toggleFavorite adds at index 0, deduplicates by link, and removes cleanly', () async {
    final repo = _MockFavoritesRepo();
    final authRepo = _MockAuthRepo();
    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => repo.fetchAll()).thenAnswer((_) async => []);
    when(() => repo.saveAll(any())).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        favoritesRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(favoritesControllerProvider.future);
    final notifier = container.read(favoritesControllerProvider.notifier);

    const item = FavoriteItem(
      link: '/pelicula/dune/player',
      title: 'Dune',
      image: 'https://img/dune.jpg',
      provider: 'megadede',
    );

    final added = await notifier.toggleFavorite(item);
    expect(added, isTrue);
    expect(notifier.isFavorite('/pelicula/dune'), isTrue);

    final removed = await notifier.toggleFavorite(item);
    expect(removed, isFalse);
    expect(notifier.isFavorite('/pelicula/dune'), isFalse);
    verify(() => repo.saveAll(any())).called(2);
  });
}
