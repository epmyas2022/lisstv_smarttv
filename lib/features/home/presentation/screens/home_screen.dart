import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_empty_view.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_error_view.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/layout/tv_top_navbar.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card_skeleton.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/catalog_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/catalog/catalog_poster_grid.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/catalog/catalog_section_header.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/continue_watching/continue_watching_section.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/hero/home_hero.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/hero/home_hero_skeleton.dart';

typedef HeroEnrichmentLoader = Future<HomeHeroData?> Function(MediaItem item);

final heroEnrichmentLoaderProvider = Provider<HeroEnrichmentLoader?>(
  (ref) => null,
);

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.filter,
    required this.onNavigateFilter,
    required this.onOpenMyList,
    required this.onOpenSearch,
    required this.onOpenProfile,
    required this.onOpenDetail,
    required this.onPlayItem,
  });

  final String? filter;
  final ValueChanged<String?> onNavigateFilter;
  final VoidCallback onOpenMyList;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenProfile;
  final void Function(String link, String? provider) onOpenDetail;
  final ValueChanged<ContinueWatchingItem> onPlayItem;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final ScrollController _continueScrollController = ScrollController();
  final FocusScopeNode _navbarScopeNode = FocusScopeNode(
    debugLabel: 'top_navbar_scope',
  );
  final FocusNode _navbarFocusNode = FocusNode(debugLabel: 'top_navbar_home');
  final FocusNode _heroPlayFocusNode = FocusNode(debugLabel: 'hero_play');
  final FocusNode _continueFirstFocusNode = FocusNode(
    debugLabel: 'continue_first',
  );
  final FocusNode _catalogFirstFocusNode = FocusNode(
    debugLabel: 'catalog_first',
  );
  final ValueNotifier<bool> _isScrolledNotifier = ValueNotifier<bool>(false);
  String? _enrichedLink;
  HomeHeroData? _enrichedHero;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _continueFirstFocusNode.addListener(_onContinueFirstFocusChanged);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _continueFirstFocusNode.removeListener(_onContinueFirstFocusChanged);
    _scrollController.dispose();
    _continueScrollController.dispose();
    _isScrolledNotifier.dispose();
    _navbarScopeNode.dispose();
    _navbarFocusNode.dispose();
    _heroPlayFocusNode.dispose();
    _continueFirstFocusNode.dispose();
    _catalogFirstFocusNode.dispose();
    super.dispose();
  }

  void _onContinueFirstFocusChanged() {
    if (_continueFirstFocusNode.hasFocus &&
        _continueScrollController.hasClients &&
        _continueScrollController.offset > 0) {
      _continueScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollToOffset(double offset) {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final target = offset.clamp(0.0, max);
    if ((_scrollController.offset - target).abs() > 8) {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollToTop() {
    _scrollToOffset(0);
  }

  void _onScroll() {
    final scrolled = _scrollController.hasClients && _scrollController.offset > 24;
    if (scrolled != _isScrolledNotifier.value) {
      _isScrolledNotifier.value = scrolled;
    }
  }

  void _maybeEnrichHero(MediaItem item) {
    if (_enrichedLink == item.link) return;
    _enrichedLink = item.link;
    _enrichedHero = null;
    final loader = ref.read(heroEnrichmentLoaderProvider);
    if (loader == null) return;
    loader(item).then((detail) {
      if (mounted && _enrichedLink == item.link && detail != null) {
        setState(() => _enrichedHero = detail);
      }
    }).catchError((_) {});
  }

  TvNavDestination get _activeDestination {
    if (widget.filter == 'peliculas') return TvNavDestination.movies;
    if (widget.filter == 'series') return TvNavDestination.series;
    return TvNavDestination.home;
  }

  String get _sectionTitle {
    if (widget.filter == 'peliculas') return 'Películas destacadas';
    if (widget.filter == 'series') return 'Series destacadas';
    return 'Explorar catálogo';
  }

  void _handleDestination(TvNavDestination dest) {
    switch (dest) {
      case TvNavDestination.home:
        widget.onNavigateFilter(null);
      case TvNavDestination.movies:
        widget.onNavigateFilter('peliculas');
      case TvNavDestination.series:
        widget.onNavigateFilter('series');
      case TvNavDestination.myList:
        widget.onOpenMyList();
    }
  }

  Future<void> _handleBackPressed() async {
    if (_navbarScopeNode.hasFocus) {
      final shouldExit = await showDialog<bool>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.surfaceBorder),
          ),
          child: SizedBox(
            width: 380,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '¿Salir de Liss TV?',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TvFocusable(
                          autofocus: true,
                          onSelect: () => Navigator.of(ctx).pop(false),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            color: AppColors.surfaceHover,
                            child: const Text(
                              'Cancelar',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TvFocusable(
                          onSelect: () => Navigator.of(ctx).pop(true),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            alignment: Alignment.center,
                            color: AppColors.brand,
                            child: const Text(
                              'Salir',
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      if (shouldExit == true) {
        await SystemNavigator.pop();
      }
      return;
    }

    _navbarFocusNode.requestFocus();
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final providersAsync = ref.watch(providersControllerProvider);
    final providersState = providersAsync.valueOrNull;

    if (providersState == null && providersAsync.isLoading) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            _HomeLoadingBody(sectionTitle: _sectionTitle),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _isScrolledNotifier,
                builder: (_, isScrolled, _) => TvTopNavbar(
                  navbarFocusScopeNode: _navbarScopeNode,
                  primaryFocusNode: _navbarFocusNode,
                  activeDestination: _activeDestination,
                  isScrolled: isScrolled,
                  onMoveDown: () {
                    if (_heroPlayFocusNode.canRequestFocus) {
                      _scrollToTop();
                      _heroPlayFocusNode.requestFocus();
                    }
                  },
                  onSelectDestination: _handleDestination,
                  onOpenSearch: widget.onOpenSearch,
                  onOpenProfile: widget.onOpenProfile,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (providersState != null) {
      final invalidMovies =
          widget.filter == 'peliculas' && !providersState.supportsMovies;
      final invalidSeries =
          widget.filter == 'series' && !providersState.supportsSeries;
      if (invalidMovies || invalidSeries) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) widget.onNavigateFilter(null);
        });
        return Scaffold(
          backgroundColor: AppColors.background,
          body: _HomeLoadingBody(sectionTitle: _sectionTitle),
        );
      }
    }

    final query = CatalogQuery(
      filter: widget.filter,
      provider: providersState?.activeProviderId,
    );
    final catalogAsync = ref.watch(catalogControllerProvider(query));
    final continueItems =
        ref.watch(continueWatchingControllerProvider).valueOrNull ?? const [];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPressed();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            catalogAsync.when(
              loading: () => _HomeLoadingBody(sectionTitle: _sectionTitle),
              error: (err, _) => AppErrorView(
                message: 'No se pudo cargar el catálogo.',
                onRetry: () => ref.invalidate(catalogControllerProvider(query)),
              ),
              data: (catalog) {
                if (catalog.items.isEmpty) {
                  return const AppEmptyView(
                    title: 'Sin resultados disponibles',
                    subtitle: 'Prueba cambiando de proveedor o categoría.',
                  );
                }

                final first = catalog.items.first;
                _maybeEnrichHero(first);
                final heroMovie = _enrichedHero ??
                    HomeHeroData(
                      link: first.link,
                      title: first.title,
                      image: first.image,
                      isSerie: first.isSerie,
                      rating: first.rating,
                      year: first.year,
                      provider: first.provider,
                      context: first.context,
                    );

                return CustomScrollView(
                  controller: _scrollController,
                  scrollCacheExtent: const ScrollCacheExtent.pixels(1400),
                  slivers: [
                    SliverToBoxAdapter(
                      child: HomeHero(
                        movie: heroMovie,
                        playFocusNode: _heroPlayFocusNode,
                        onHeroFocused: _scrollToTop,
                        onMoveUp: () {
                          if (_navbarFocusNode.context != null &&
                              _navbarFocusNode.canRequestFocus) {
                            _scrollToTop();
                            _navbarFocusNode.requestFocus();
                            return true;
                          }
                          return false;
                        },
                        onMoveDown: () {
                          if (continueItems.isNotEmpty) {
                            _scrollToOffset(220);
                            if (_continueScrollController.hasClients &&
                                _continueScrollController.offset > 0) {
                              _continueScrollController.animateTo(
                                0,
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                              );
                            }
                            if (_continueFirstFocusNode.context != null &&
                                _continueFirstFocusNode.canRequestFocus) {
                              _continueFirstFocusNode.requestFocus();
                              return true;
                            }
                            if (_continueScrollController.hasClients) {
                              _continueScrollController.jumpTo(0);
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted &&
                                    _continueFirstFocusNode.context != null &&
                                    _continueFirstFocusNode.canRequestFocus) {
                                  _continueFirstFocusNode.requestFocus();
                                }
                              });
                              return true;
                            }
                          }
                          if (_catalogFirstFocusNode.context != null &&
                              _catalogFirstFocusNode.canRequestFocus) {
                            _scrollToOffset(360);
                            _catalogFirstFocusNode.requestFocus();
                            return true;
                          }
                          return false;
                        },
                        onPlay: () {
                          if (heroMovie.isSerie) {
                            widget.onOpenDetail(
                              heroMovie.link,
                              heroMovie.provider,
                            );
                          } else {
                            widget.onPlayItem(
                              ContinueWatchingItem(
                                title: heroMovie.title,
                                image: heroMovie.image,
                                backgroundImage: heroMovie.backgroundImage,
                                link: heroMovie.link,
                                currentTime: 0,
                                duration: 0,
                                provider: heroMovie.provider,
                                context: heroMovie.context,
                              ),
                            );
                          }
                        },
                        onMoreInfo: () => widget.onOpenDetail(
                          heroMovie.link,
                          heroMovie.provider,
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: ContinueWatchingSection(
                        items: continueItems,
                        firstItemFocusNode: _continueFirstFocusNode,
                        scrollController: _continueScrollController,
                        onSectionFocused: () {
                          if (_scrollController.hasClients &&
                              _scrollController.offset < 180) {
                            _scrollToOffset(220);
                          }
                        },
                        onPlay: widget.onPlayItem,
                        onOpenDetail: (item) =>
                            widget.onOpenDetail(item.normalizedLink, item.provider),
                        onRemove: (item) => ref
                            .read(continueWatchingControllerProvider.notifier)
                            .remove(item.normalizedLink),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: CatalogSectionHeader(
                        title: _sectionTitle,
                        count: catalog.items.length,
                      ),
                    ),
                    CatalogPosterGrid(
                      items: catalog.items,
                      firstItemFocusNode: _catalogFirstFocusNode,
                      isLoadingMore: catalog.isLoadingMore,
                      onSelectItem: (item) =>
                          widget.onOpenDetail(item.link, item.provider),
                      onNearEnd: () => ref
                          .read(catalogControllerProvider(query).notifier)
                          .loadNextPage(),
                    ),
                  ],
                );
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _isScrolledNotifier,
                builder: (_, isScrolled, _) => TvTopNavbar(
                  navbarFocusScopeNode: _navbarScopeNode,
                  primaryFocusNode: _navbarFocusNode,
                  activeDestination: _activeDestination,
                  isScrolled: isScrolled,
                  onMoveDown: () {
                    if (_heroPlayFocusNode.canRequestFocus) {
                      _scrollToTop();
                      _heroPlayFocusNode.requestFocus();
                    }
                  },
                  onSelectDestination: _handleDestination,
                  onOpenSearch: widget.onOpenSearch,
                  onOpenProfile: widget.onOpenProfile,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeLoadingBody extends StatelessWidget {
  const _HomeLoadingBody({required this.sectionTitle});

  final String sectionTitle;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverToBoxAdapter(child: HomeHeroSkeleton()),
        SliverToBoxAdapter(
          child: CatalogSectionHeader(title: sectionTitle, count: 0),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(48, 20, 48, 48),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              mainAxisSpacing: 20,
              crossAxisSpacing: 18,
              childAspectRatio: 2 / 3,
            ),
            delegate: SliverChildBuilderDelegate(
              (_, _) => const PosterCardSkeleton(),
              childCount: 12,
            ),
          ),
        ),
      ],
    );
  }
}
