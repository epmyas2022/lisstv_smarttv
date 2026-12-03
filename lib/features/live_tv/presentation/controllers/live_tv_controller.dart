import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_favorites_storage.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_tv_api_repository.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/repositories/live_tv_repository.dart';

const String kLiveCategoryAll = '__ALL__';
const String kLiveCategoryFavorites = '__FAVORITES__';

final liveTvRepositoryProvider = Provider<LiveTvRepository>(
  (ref) => LiveTvApiRepository(ref.watch(apiClientProvider)),
);

final liveFavoritesStorageProvider = Provider<LiveFavoritesStorage>(
  (_) => LiveFavoritesStorage(),
);

class LiveTvState {
  const LiveTvState({
    required this.channels,
    required this.categories,
    required this.activeChannelId,
    required this.selectedCategory,
    required this.favoriteIds,
    required this.searchQuery,
  });

  final List<LiveChannel> channels;
  final List<String> categories;
  final String? activeChannelId;
  final String selectedCategory;
  final Set<String> favoriteIds;
  final String searchQuery;

  bool isFavorite(String channelId) => favoriteIds.contains(channelId);

  LiveChannel? get activeChannel {
    if (channels.isEmpty) return null;
    if (activeChannelId != null) {
      for (final ch in channels) {
        if (ch.id == activeChannelId) return ch;
      }
    }
    return channels.first;
  }

  List<LiveChannel> get filteredChannels {
    if (selectedCategory == kLiveCategoryAll) {
      return channels;
    }
    if (selectedCategory == kLiveCategoryFavorites) {
      return channels
          .where((ch) => favoriteIds.contains(ch.id))
          .toList(growable: false);
    }
    return channels
        .where((ch) => ch.group == selectedCategory)
        .toList(growable: false);
  }

  List<LiveChannel> get favoriteChannels => channels
      .where((ch) => favoriteIds.contains(ch.id))
      .toList(growable: false);

  List<LiveChannel> get searchResults {
    final trimmed = searchQuery.trim().toLowerCase();
    if (trimmed.isEmpty) return const [];
    return channels.where((ch) {
      return ch.name.toLowerCase().contains(trimmed) ||
          ch.group.toLowerCase().contains(trimmed) ||
          ch.formattedNumber.contains(trimmed) ||
          ch.number.toString() == trimmed;
    }).toList(growable: false);
  }

  Map<String, List<LiveChannel>> get groupedChannels {
    final map = <String, List<LiveChannel>>{};
    for (final ch in channels) {
      map.putIfAbsent(ch.group, () => <LiveChannel>[]).add(ch);
    }
    final sortedKeys = map.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return {
      for (final key in sortedKeys) key: List.unmodifiable(map[key]!),
    };
  }

  LiveTvState copyWith({
    List<LiveChannel>? channels,
    List<String>? categories,
    String? activeChannelId,
    String? selectedCategory,
    Set<String>? favoriteIds,
    String? searchQuery,
  }) {
    return LiveTvState(
      channels: channels ?? this.channels,
      categories: categories ?? this.categories,
      activeChannelId: activeChannelId ?? this.activeChannelId,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      favoriteIds: favoriteIds ?? this.favoriteIds,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class LiveTvController extends AsyncNotifier<LiveTvState> {
  @override
  Future<LiveTvState> build() async {
    final repo = ref.watch(liveTvRepositoryProvider);
    final storage = ref.watch(liveFavoritesStorageProvider);

    final results = await Future.wait<Object>([
      repo.getChannels(),
      storage.load(),
    ]);

    final catalog = results[0] as LiveCatalog;
    final favorites = results[1] as Set<String>;

    final categoryList = catalog.categories.isNotEmpty
        ? catalog.categories
        : (catalog.channels.map((c) => c.group).toSet().toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));

    return LiveTvState(
      channels: catalog.channels,
      categories: categoryList,
      activeChannelId:
          catalog.channels.isNotEmpty ? catalog.channels.first.id : null,
      selectedCategory: kLiveCategoryAll,
      favoriteIds: favorites,
      searchQuery: '',
    );
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(build);
  }

  void selectChannel(LiveChannel channel) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(activeChannelId: channel.id));
  }

  LiveChannel? zapByOffset(int offset) {
    final current = state.valueOrNull;
    if (current == null) return null;
    final active = current.activeChannel;
    if (active == null) return null;

    final pool = current.filteredChannels.isNotEmpty
        ? current.filteredChannels
        : current.channels;
    if (pool.isEmpty) return null;

    final currentIdx = pool.indexWhere((ch) => ch.id == active.id);
    final baseIdx = currentIdx >= 0 ? currentIdx : 0;
    final nextIdx = ((baseIdx + offset) % pool.length + pool.length) % pool.length;
    final nextChannel = pool[nextIdx];
    state = AsyncData(current.copyWith(activeChannelId: nextChannel.id));
    return nextChannel;
  }

  void selectCategory(String category) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(selectedCategory: category));
  }

  Future<void> toggleFavorite(String channelId) async {
    final current = state.valueOrNull;
    if (current == null) return;
    final next = Set<String>.from(current.favoriteIds);
    if (!next.add(channelId)) {
      next.remove(channelId);
    }
    state = AsyncData(current.copyWith(favoriteIds: next));
    await ref.read(liveFavoritesStorageProvider).save(next);
  }

  void setSearchQuery(String query) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(searchQuery: query));
  }
}

final liveTvControllerProvider =
    AsyncNotifierProvider<LiveTvController, LiveTvState>(
  LiveTvController.new,
);
