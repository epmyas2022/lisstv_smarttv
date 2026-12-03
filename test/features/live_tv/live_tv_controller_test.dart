import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_favorites_storage.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/repositories/live_tv_repository.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/controllers/live_tv_controller.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockLiveTvRepository extends Mock implements LiveTvRepository {}

LiveChannel _channel(int number, String name, String group) => LiveChannel(
      id: 'ch-$number',
      number: number,
      name: name,
      group: group,
      logo: 'https://cdn.example.com/$number.png',
      streamHint: LiveStreamHint.hls,
      playbackUrl: 'https://lisstv.isaacdev.site/api/live/stream?channelId=ch-$number',
    );

void main() {
  late _MockLiveTvRepository repo;
  late LiveCatalog catalog;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      LiveFavoritesStorage.storageKey: ['ch-2'],
    });
    repo = _MockLiveTvRepository();
    catalog = LiveCatalog(
      total: 4,
      categories: const ['Cine', 'Deportes', 'Noticias'],
      channels: [
        _channel(1, 'ESPN', 'Deportes'),
        _channel(2, 'CNN', 'Noticias'),
        _channel(3, 'Fox Sports', 'Deportes'),
        _channel(10, 'HBO', 'Cine'),
      ],
    );
    when(() => repo.getChannels()).thenAnswer((_) async => catalog);
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        liveTvRepositoryProvider.overrideWithValue(repo),
        liveFavoritesStorageProvider.overrideWithValue(LiveFavoritesStorage()),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('loads catalog + stored favorites and selects first channel', () async {
    final container = createContainer();
    final state = await container.read(liveTvControllerProvider.future);

    expect(state.channels, hasLength(4));
    expect(state.activeChannel?.id, 'ch-1');
    expect(state.selectedCategory, kLiveCategoryAll);
    expect(state.favoriteIds, {'ch-2'});
    expect(state.isFavorite('ch-2'), isTrue);
  });

  test('selectCategory filters shelf without changing activeChannel', () async {
    final container = createContainer();
    await container.read(liveTvControllerProvider.future);

    final notifier = container.read(liveTvControllerProvider.notifier);
    notifier.selectCategory('Noticias');

    final state = container.read(liveTvControllerProvider).requireValue;
    expect(state.activeChannel?.id, 'ch-1');
    expect(state.filteredChannels.map((c) => c.id), ['ch-2']);
  });

  test('zapByOffset wraps circularly within filteredChannels and handles active outside pool', () async {
    final container = createContainer();
    await container.read(liveTvControllerProvider.future);

    final notifier = container.read(liveTvControllerProvider.notifier);
    notifier.selectCategory('Deportes'); // ch-1, ch-3

    expect(notifier.zapByOffset(1)?.id, 'ch-3');
    expect(notifier.zapByOffset(1)?.id, 'ch-1');
    expect(notifier.zapByOffset(-1)?.id, 'ch-3');

    // Switch filter to Noticias (ch-2 only) while active is ch-3 (outside pool)
    notifier.selectCategory('Noticias');
    // baseIdx = 0 -> (0 + 1) % 1 == 0 -> ch-2
    expect(notifier.zapByOffset(1)?.id, 'ch-2');
  });

  test('unfavoriting last favorite while in Favoritos falls back to all channels on zap', () async {
    final container = createContainer();
    await container.read(liveTvControllerProvider.future);

    final notifier = container.read(liveTvControllerProvider.notifier);
    notifier.selectCategory(kLiveCategoryFavorites);
    expect(
      container.read(liveTvControllerProvider).requireValue.filteredChannels.map((c) => c.id),
      ['ch-2'],
    );

    await notifier.toggleFavorite('ch-2');
    final afterUnfav = container.read(liveTvControllerProvider).requireValue;
    expect(afterUnfav.filteredChannels, isEmpty);

    // Must not throw RangeError; falls back to all channels (active is ch-1 -> next is ch-2)
    expect(notifier.zapByOffset(1)?.id, 'ch-2');
  });

  test('setSearchQuery filters by name, group, zero-padded number, and exact number', () async {
    final container = createContainer();
    await container.read(liveTvControllerProvider.future);

    final notifier = container.read(liveTvControllerProvider.notifier);

    notifier.setSearchQuery('fox');
    expect(
      container.read(liveTvControllerProvider).requireValue.searchResults.map((c) => c.id),
      ['ch-3'],
    );

    notifier.setSearchQuery('deportes');
    expect(
      container.read(liveTvControllerProvider).requireValue.searchResults.map((c) => c.id),
      ['ch-1', 'ch-3'],
    );

    notifier.setSearchQuery('02');
    expect(
      container.read(liveTvControllerProvider).requireValue.searchResults.map((c) => c.id),
      ['ch-2'],
    );

    notifier.setSearchQuery('10');
    expect(
      container.read(liveTvControllerProvider).requireValue.searchResults.map((c) => c.id),
      ['ch-10'],
    );
  });

  test('toggleFavorite persists changes to SharedPreferences', () async {
    final container = createContainer();
    await container.read(liveTvControllerProvider.future);

    final notifier = container.read(liveTvControllerProvider.notifier);
    await notifier.toggleFavorite('ch-1');

    final persisted = await LiveFavoritesStorage().load();
    expect(persisted, {'ch-2', 'ch-1'});
  });
}
