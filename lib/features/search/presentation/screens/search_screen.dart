import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_empty_view.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_error_view.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/input/tv_onscreen_keyboard.dart';
import 'package:lisstv_smarttv/core/widgets/layout/tv_top_navbar.dart';
import 'package:lisstv_smarttv/features/search/presentation/controllers/recent_searches_controller.dart';
import 'package:lisstv_smarttv/features/search/presentation/controllers/search_controller.dart';
import 'package:lisstv_smarttv/features/search/presentation/widgets/search_discovery_panel.dart';
import 'package:lisstv_smarttv/features/search/presentation/widgets/search_results_grid.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:material_ui/material_ui.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({
    super.key,
    required this.onNavigateFilter,
    required this.onOpenMyList,
    this.onOpenLiveTv,
    required this.onOpenProfile,
    required this.onOpenDetail,
  });

  final ValueChanged<String?> onNavigateFilter;
  final VoidCallback onOpenMyList;
  final VoidCallback? onOpenLiveTv;
  final VoidCallback onOpenProfile;
  final void Function(String link, String? provider) onOpenDetail;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final FocusScopeNode _navbarScopeNode = FocusScopeNode(
    debugLabel: 'search_navbar_scope',
  );
  final FocusNode _navbarFocusNode = FocusNode(
    debugLabel: 'search_navbar_home',
  );
  final FocusNode _micFocusNode = FocusNode(
    debugLabel: 'search_mic_btn',
  );
  final FocusNode _keyboardFirstKeyNode = FocusNode(
    debugLabel: 'search_keyboard_first',
  );
  final FocusNode _firstResultFocusNode = FocusNode(
    debugLabel: 'search_first_result',
  );
  String _query = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _keyboardFirstKeyNode.canRequestFocus) {
        _keyboardFirstKeyNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _navbarScopeNode.dispose();
    _navbarFocusNode.dispose();
    _micFocusNode.dispose();
    _keyboardFirstKeyNode.dispose();
    _firstResultFocusNode.dispose();
    super.dispose();
  }

  Future<void> _startVoiceSearch() async {
    final spoken = await ref.read(tvLauncherBridgeProvider).startVoiceSearch();
    if (!mounted) return;
    if (spoken != null && spoken.trim().isNotEmpty) {
      await _runImmediateSearch(spoken.trim());
    } else if (_micFocusNode.canRequestFocus) {
      _micFocusNode.requestFocus();
    }
  }

  Future<void> _runImmediateSearch(String rawQuery) async {
    final clean = rawQuery.trim();
    if (clean.isEmpty) return;
    _debounce?.cancel();
    setState(() => _query = clean);
    unawaited(ref.read(recentSearchesProvider.notifier).add(clean));
    await ref.read(searchControllerProvider.notifier).search(clean);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusResults();
    });
  }

  void _focusKeyboard() {
    if (_keyboardFirstKeyNode.canRequestFocus) {
      _keyboardFirstKeyNode.requestFocus();
    }
  }

  void _focusResults() {
    if (_firstResultFocusNode.context != null &&
        _firstResultFocusNode.canRequestFocus) {
      _firstResultFocusNode.requestFocus();
    }
  }

  void _scheduleSearch(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      ref.read(searchControllerProvider.notifier).clear();
      return;
    }
    if (trimmed.length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) {
        ref.read(searchControllerProvider.notifier).search(trimmed);
      }
    });
  }

  void _onChar(String char) {
    setState(() => _query = '$_query$char');
    _scheduleSearch(_query);
  }

  void _onBackspace() {
    if (_query.isEmpty) return;
    setState(() => _query = _query.substring(0, _query.length - 1));
    _scheduleSearch(_query);
  }

  void _onClear() {
    _debounce?.cancel();
    setState(() => _query = '');
    ref.read(searchControllerProvider.notifier).clear();
  }

  void _onSubmit() {
    _debounce?.cancel();
    final trimmed = _query.trim();
    if (trimmed.isEmpty) return;
    unawaited(ref.read(recentSearchesProvider.notifier).add(trimmed));
    ref.read(searchControllerProvider.notifier).search(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchControllerProvider);
    final recentSearches =
        ref.watch(recentSearchesProvider).valueOrNull ?? const <String>[];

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
              activeDestination: null,
              isScrolled: true,
              onMoveDown: _focusKeyboard,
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
                if (dest == TvNavDestination.myList) widget.onOpenMyList();
              },
              onOpenSearch: _focusKeyboard,
              onOpenProfile: widget.onOpenProfile,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConfig.tvOverscanHorizontal,
                  16,
                  AppConfig.tvOverscanHorizontal,
                  16,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 310,
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _SearchQueryDisplay(query: _query),
                                ),
                                const SizedBox(width: 8),
                                Focus(
                                  canRequestFocus: false,
                                  skipTraversal: true,
                                  onKeyEvent: (_, event) {
                                    if (event is! KeyDownEvent) {
                                      return KeyEventResult.ignored;
                                    }
                                    if (event.logicalKey ==
                                        LogicalKeyboardKey.arrowUp) {
                                      if (_navbarFocusNode.canRequestFocus) {
                                        _navbarFocusNode.requestFocus();
                                      }
                                      return KeyEventResult.handled;
                                    }
                                    if (event.logicalKey ==
                                        LogicalKeyboardKey.arrowDown) {
                                      _focusKeyboard();
                                      return KeyEventResult.handled;
                                    }
                                    if (event.logicalKey ==
                                        LogicalKeyboardKey.arrowRight) {
                                      _focusResults();
                                      return KeyEventResult.handled;
                                    }
                                    return KeyEventResult.ignored;
                                  },
                                  child: TvFocusable(
                                    focusNode: _micFocusNode,
                                    ensureVisible: false,
                                    focusScale: 1.08,
                                    focusBorderColor: AppColors.textPrimary,
                                    borderRadius: const BorderRadius.all(
                                      Radius.circular(14),
                                    ),
                                    onSelect: _startVoiceSearch,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.brand,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: const Icon(
                                        Icons.mic_rounded,
                                        color: AppColors.textPrimary,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            TvOnscreenKeyboard(
                              compact: true,
                              firstKeyFocusNode: _keyboardFirstKeyNode,
                              submitLabel: 'Buscar',
                              onChar: _onChar,
                              onBackspace: _onBackspace,
                              onClear: _onClear,
                              onSubmit: _onSubmit,
                              onMoveUpFromTopRow: () {
                                if (_micFocusNode.canRequestFocus) {
                                  _micFocusNode.requestFocus();
                                }
                              },
                              onMoveRightFromEnd: _focusResults,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: searchState.loading
                          ? const Center(child: CircularProgressIndicator())
                          : searchState.error != null
                              ? AppErrorView(
                                  message: searchState.error!,
                                  onRetry: () => ref
                                      .read(searchControllerProvider.notifier)
                                      .search(searchState.query),
                                )
                              : searchState.query.isEmpty
                                  ? SearchDiscoveryPanel(
                                      recentSearches: recentSearches,
                                      firstFocusNode: _firstResultFocusNode,
                                      onSelectQuery: _runImmediateSearch,
                                      onRemoveRecent: (q) => ref
                                          .read(recentSearchesProvider.notifier)
                                          .remove(q),
                                      onClearAllRecent: () => ref
                                          .read(recentSearchesProvider.notifier)
                                          .clearAll(),
                                    )
                                  : searchState.items.isEmpty
                                      ? AppEmptyView(
                                          title:
                                              'Sin resultados para "${searchState.query}"',
                                        )
                                      : Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 12,
                                              ),
                                              child: Text(
                                                'Resultados para "${searchState.query}" · ${searchState.items.length} ${searchState.items.length == 1 ? 'título' : 'títulos'}',
                                                style: const TextStyle(
                                                  color: AppColors.textSecondary,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                            Expanded(
                                              child: SearchResultsGrid(
                                                items: searchState.items,
                                                firstItemFocusNode:
                                                    _firstResultFocusNode,
                                                onSelectItem: (item) {
                                                  unawaited(
                                                    ref
                                                        .read(
                                                          recentSearchesProvider
                                                              .notifier,
                                                        )
                                                        .add(searchState.query),
                                                  );
                                                  widget.onOpenDetail(
                                                    item.link,
                                                    item.provider,
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchQueryDisplay extends StatelessWidget {
  const _SearchQueryDisplay({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final hasText = query.isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasText
              ? AppColors.brand.withValues(alpha: 0.75)
              : AppColors.surfaceBorder,
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, color: AppColors.brand, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              hasText ? query : 'Escribe para buscar...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 16,
                    color: hasText ? AppColors.textPrimary : AppColors.textMuted,
                    fontWeight: hasText ? FontWeight.w600 : FontWeight.w400,
                  ),
            ),
          ),
          if (hasText)
            Container(
              width: 2,
              height: 18,
              color: AppColors.brand,
            ),
        ],
      ),
    );
  }
}
