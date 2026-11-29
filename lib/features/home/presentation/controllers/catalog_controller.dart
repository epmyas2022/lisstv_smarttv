import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';

class CatalogQuery {
  const CatalogQuery({this.filter, this.provider});

  final String? filter;
  final String? provider;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CatalogQuery &&
          filter == other.filter &&
          provider == other.provider;

  @override
  int get hashCode => Object.hash(filter, provider);
}

class CatalogState {
  const CatalogState({
    required this.items,
    required this.page,
    required this.hasMore,
    this.isLoadingMore = false,
  });

  final List<MediaItem> items;
  final int page;
  final bool hasMore;
  final bool isLoadingMore;

  CatalogState copyWith({
    List<MediaItem>? items,
    int? page,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return CatalogState(
      items: items ?? this.items,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

final catalogControllerProvider = AsyncNotifierProviderFamily<
    CatalogController, CatalogState, CatalogQuery>(
  CatalogController.new,
);

class CatalogController
    extends FamilyAsyncNotifier<CatalogState, CatalogQuery> {
  @override
  Future<CatalogState> build(CatalogQuery arg) async {
    final result = await ref.read(catalogRepositoryProvider).getCatalog(
          provider: arg.provider,
          filter: arg.filter,
          page: 1,
        );
    return CatalogState(
      items: result.items,
      page: 1,
      hasMore: result.hasMore,
    );
  }

  Future<void> loadNextPage() async {
    final current = state.valueOrNull;
    if (current == null || !current.hasMore || current.isLoadingMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));
    try {
      final nextPage = current.page + 1;
      final result = await ref.read(catalogRepositoryProvider).getCatalog(
            provider: arg.provider,
            filter: arg.filter,
            page: nextPage,
          );
      state = AsyncData(
        CatalogState(
          items: [...current.items, ...result.items],
          page: nextPage,
          hasMore: result.hasMore,
        ),
      );
    } catch (_) {
      state = AsyncData(current.copyWith(isLoadingMore: false));
    }
  }
}
