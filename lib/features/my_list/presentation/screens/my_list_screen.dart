import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_empty_view.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_error_view.dart';
import 'package:lisstv_smarttv/core/widgets/layout/tv_top_navbar.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/catalog/catalog_section_header.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/controllers/favorites_controller.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/widgets/favorite_poster_card.dart';

class MyListScreen extends ConsumerStatefulWidget {
  const MyListScreen({
    super.key,
    required this.onNavigateFilter,
    this.onOpenLiveTv,
    required this.onOpenSearch,
    required this.onOpenProfile,
    required this.onOpenDetail,
  });

  final ValueChanged<String?> onNavigateFilter;
  final VoidCallback? onOpenLiveTv;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenProfile;
  final void Function(String link, String? provider) onOpenDetail;

  @override
  ConsumerState<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends ConsumerState<MyListScreen> {
  final FocusScopeNode _navbarScopeNode = FocusScopeNode(
    debugLabel: 'my_list_navbar_scope',
  );
  final FocusNode _navbarFocusNode = FocusNode(
    debugLabel: 'my_list_navbar_home',
  );
  final FocusNode _firstItemFocusNode = FocusNode(
    debugLabel: 'my_list_first_item',
  );
  bool _didInitialFocus = false;

  @override
  void dispose() {
    _navbarScopeNode.dispose();
    _navbarFocusNode.dispose();
    _firstItemFocusNode.dispose();
    super.dispose();
  }

  void _ensureInitialFocus({required bool hasItems}) {
    if (_didInitialFocus) return;
    _didInitialFocus = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = hasItems ? _firstItemFocusNode : _navbarFocusNode;
      if (target.canRequestFocus) {
        target.requestFocus();
      }
    });
  }

  void _moveToGrid() {
    if (_firstItemFocusNode.canRequestFocus) {
      _firstItemFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final favoritesAsync = ref.watch(favoritesControllerProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (!_navbarScopeNode.hasFocus && _navbarFocusNode.canRequestFocus) {
          _navbarFocusNode.requestFocus();
        } else {
          widget.onNavigateFilter(null);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            TvTopNavbar(
              navbarFocusScopeNode: _navbarScopeNode,
              primaryFocusNode: _navbarFocusNode,
              activeDestination: TvNavDestination.myList,
              isScrolled: true,
              onMoveDown: _moveToGrid,
              onSelectDestination: (dest) {
                if (dest == TvNavDestination.home) widget.onNavigateFilter(null);
                if (dest == TvNavDestination.movies) {
                  widget.onNavigateFilter('peliculas');
                }
                if (dest == TvNavDestination.series) {
                  widget.onNavigateFilter('series');
                }
                if (dest == TvNavDestination.liveTv) {
                  widget.onOpenLiveTv?.call();
                }
              },
              onOpenSearch: widget.onOpenSearch,
              onOpenProfile: widget.onOpenProfile,
            ),
            Expanded(
              child: favoritesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => AppErrorView(
                  message: 'No se pudo cargar Mi Lista.',
                  onRetry: () => ref.invalidate(favoritesControllerProvider),
                ),
                data: (items) {
                  _ensureInitialFocus(hasItems: items.isNotEmpty);
                  if (items.isEmpty) {
                    return const AppEmptyView(
                      icon: Icons.bookmark_border_rounded,
                      title: 'Tu lista está vacía',
                      subtitle:
                          'Agrega películas o series desde su página de detalle.',
                    );
                  }

                  return FocusTraversalGroup(
                    policy: ReadingOrderTraversalPolicy(),
                    child: CustomScrollView(
                      scrollCacheExtent: const ScrollCacheExtent.pixels(1000),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.only(top: 20),
                          sliver: SliverToBoxAdapter(
                            child: CatalogSectionHeader(
                              title: 'Mi Lista',
                              count: items.length,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(
                            AppConfig.tvOverscanHorizontal,
                            20,
                            AppConfig.tvOverscanHorizontal,
                            48,
                          ),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 6,
                              mainAxisSpacing: 20,
                              crossAxisSpacing: 18,
                              childAspectRatio: 2 / 3,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (_, index) {
                                final item = items[index];
                                return FavoritePosterCard(
                                  focusNode:
                                      index == 0 ? _firstItemFocusNode : null,
                                  autofocus: index == 0,
                                  item: item,
                                  onSelect: () => widget.onOpenDetail(
                                    item.normalizedLink,
                                    item.provider,
                                  ),
                                  onRemove: () => ref
                                      .read(
                                        favoritesControllerProvider.notifier,
                                      )
                                      .removeFavorite(item.normalizedLink),
                                );
                              },
                              childCount: items.length,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
