import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';

class SearchState {
  const SearchState({
    this.query = '',
    this.items = const [],
    this.loading = false,
    this.error,
  });

  final String query;
  final List<MediaItem> items;
  final bool loading;
  final String? error;
}

final searchControllerProvider =
    NotifierProvider<SearchController, SearchState>(SearchController.new);

class SearchController extends Notifier<SearchState> {
  @override
  SearchState build() => const SearchState();

  Future<void> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) {
      state = const SearchState();
      return;
    }

    state = SearchState(query: query, items: state.items, loading: true);
    try {
      final providerId =
          ref.read(providersControllerProvider).valueOrNull?.activeProviderId;
      final result = await ref.read(catalogRepositoryProvider).getCatalog(
            provider: providerId,
            search: query,
            page: 1,
          );
      state = SearchState(query: query, items: result.items, loading: false);
    } catch (_) {
      state = SearchState(
        query: query,
        loading: false,
        error: 'No se pudo completar la búsqueda.',
      );
    }
  }

  void clear() => state = const SearchState();
}
