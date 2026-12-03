import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_error_view.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/presentation/controllers/detail_controller.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/detail_hero_backdrop.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/detail_skeleton.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/episode_row_tile.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/season_selector.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/controllers/favorites_controller.dart';

class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({
    super.key,
    required this.link,
    this.provider,
    required this.onPlay,
    required this.onBack,
  });

  final String link;
  final String? provider;
  final ValueChanged<ContinueWatchingItem> onPlay;
  final VoidCallback onBack;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  final ScrollController _scrollController = ScrollController();
  String? _selectedSeason;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToTop() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _playEpisode(
    MediaDetail detail,
    Episode ep, {
    double startTime = 0,
    double duration = 0,
  }) {
    final epProvider = (ep.context?['provider'] as String?) ?? detail.provider;
    final next = buildNextEpisodeChain(
      seriesTitle: detail.title,
      seasons: detail.seasons,
      current: ep,
      provider: detail.provider,
      backgroundImage: detail.backgroundImage,
    );
    widget.onPlay(
      ContinueWatchingItem(
        title: '${detail.title} - ${ep.title}',
        image: ep.image.isNotEmpty ? ep.image : detail.image,
        backgroundImage: detail.backgroundImage,
        link: ep.link,
        currentTime: startTime,
        duration: duration,
        provider: epProvider,
        context: ep.context,
        next: next,
      ),
    );
  }

  ({
    ContinueWatchingItem item,
    String? seasonNumber,
    Episode? episode,
  })? _findResumeMatch(
    MediaDetail detail,
    List<ContinueWatchingItem> continueItems,
  ) {
    if (continueItems.isEmpty) return null;
    if (detail.isSerie && detail.seasons.isNotEmpty) {
      for (final item in continueItems) {
        if (item.currentTime <= 10) continue;
        for (final season in detail.seasons) {
          for (final ep in season.episodes) {
            if (ep.link == item.normalizedLink) {
              return (
                item: item,
                seasonNumber: season.season,
                episode: ep,
              );
            }
          }
        }
      }
      return null;
    }

    for (final item in continueItems) {
      if (item.currentTime > 10 && item.normalizedLink == detail.link) {
        return (item: item, seasonNumber: null, episode: null);
      }
    }
    return null;
  }

  void _playPrimary(
    MediaDetail detail,
    List<ContinueWatchingItem> continueItems,
  ) {
    final resume = _findResumeMatch(detail, continueItems);
    if (resume != null) {
      if (resume.episode != null) {
        _playEpisode(
          detail,
          resume.episode!,
          startTime: resume.item.currentTime,
          duration: resume.item.duration,
        );
        return;
      }
      widget.onPlay(
        ContinueWatchingItem(
          title: detail.title,
          image: detail.image,
          backgroundImage: detail.backgroundImage,
          link: detail.link,
          currentTime: resume.item.currentTime,
          duration: resume.item.duration,
          provider: detail.provider,
          context: detail.context,
        ),
      );
      return;
    }

    if (detail.isSerie && detail.seasons.isNotEmpty) {
      final firstSeason = detail.seasons.first;
      if (firstSeason.episodes.isNotEmpty) {
        _playEpisode(detail, firstSeason.episodes.first);
        return;
      }
    }
    widget.onPlay(
      ContinueWatchingItem(
        title: detail.title,
        image: detail.image,
        backgroundImage: detail.backgroundImage,
        link: detail.link,
        currentTime: 0,
        duration: 0,
        provider: detail.provider,
        context: detail.context,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = DetailQuery(link: widget.link, provider: widget.provider);
    final detailAsync = ref.watch(detailControllerProvider(query));
    final favs = ref.watch(favoritesControllerProvider).valueOrNull ?? const [];
    final continueItems =
        ref.watch(continueWatchingControllerProvider).valueOrNull ?? const [];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: detailAsync.when(
        loading: () => const DetailSkeleton(),
        error: (_, _) => AppErrorView(
          message: 'No se pudo cargar el detalle de este título.',
          onRetry: () => ref.invalidate(detailControllerProvider(query)),
        ),
        data: (detail) {
          final isFav = favs.any((f) => f.normalizedLink == detail.link);
          final resume = _findResumeMatch(detail, continueItems);
          final activeSeasonKey = _selectedSeason ??
              resume?.seasonNumber ??
              (detail.seasons.isNotEmpty ? detail.seasons.first.season : null);
          final currentSeason = detail.seasons
              .where((s) => s.season == activeSeasonKey)
              .firstOrNull;
          final progressByLink = <String, ContinueWatchingItem>{
            for (final item in continueItems) item.normalizedLink: item,
          };

          String? primaryPlayLabel;
          double? resumeProgress;
          String? resumeRemainingLabel;
          if (resume != null) {
            if (resume.episode != null && resume.seasonNumber != null) {
              primaryPlayLabel =
                  'Continuar T${resume.seasonNumber} · E${resume.episode!.numberEpisode}';
            } else {
              primaryPlayLabel =
                  'Reanudar · ${MediaFormatters.formatTime(resume.item.currentTime)}';
            }
            resumeProgress = resume.item.progress;
            final rem = resume.item.duration - resume.item.currentTime;
            if (rem > 0) {
              resumeRemainingLabel = MediaFormatters.formatRemaining(rem);
            }
          }

          return CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: DetailHeroBackdrop(
                  detail: detail,
                  isFavorite: isFav,
                  playLabel: primaryPlayLabel,
                  resumeProgress: resumeProgress,
                  resumeRemainingLabel: resumeRemainingLabel,
                  onActionFocused: _scrollToTop,
                  onPlay: () => _playPrimary(detail, continueItems),
                  onToggleFavorite: () => ref
                      .read(favoritesControllerProvider.notifier)
                      .toggleFavorite(
                        FavoriteItem(
                          link: detail.link,
                          title: detail.title,
                          image: detail.image,
                          rating: detail.rating,
                          year: detail.year,
                          backgroundImage: detail.backgroundImage,
                          duration: detail.duration,
                          caption: detail.caption,
                          tags: detail.tags,
                          type: detail.type,
                          provider: detail.provider,
                        ),
                      ),
                  onBack: widget.onBack,
                ),
              ),
              if (detail.seasons.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.symmetric(
                      horizontal: AppConfig.tvOverscanHorizontal,
                    ),
                    padding: const EdgeInsets.only(top: 20, bottom: 14),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppColors.surfaceBorder),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 4,
                              height: 22,
                              decoration: BoxDecoration(
                                color: AppColors.brand,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Episodios',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x16FFFFFF),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${currentSeason?.episodes.length ?? 0} '
                                '${(currentSeason?.episodes.length ?? 0) == 1 ? 'episodio' : 'episodios'}',
                                style: const TextStyle(
                                  color: Color(0xCCFFFFFF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (detail.seasons.length > 1 &&
                            activeSeasonKey != null) ...[
                          const SizedBox(height: 10),
                          SeasonSelector(
                            seasons: detail.seasons,
                            activeSeason: activeSeasonKey,
                            onSelectSeason: (s) =>
                                setState(() => _selectedSeason = s),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppConfig.tvOverscanHorizontal,
                    0,
                    AppConfig.tvOverscanHorizontal,
                    56,
                  ),
                  sliver: SliverList.separated(
                    itemCount: currentSeason?.episodes.length ?? 0,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (_, index) {
                      final ep = currentSeason!.episodes[index];
                      final epProgress = progressByLink[ep.link];
                      return EpisodeRowTile(
                        episode: ep,
                        seasonNumber: activeSeasonKey,
                        fallbackImage: detail.backgroundImage ?? detail.image,
                        progress: epProgress?.progress ?? 0,
                        onSelect: () => _playEpisode(
                          detail,
                          ep,
                          startTime: epProgress?.currentTime ?? 0,
                          duration: epProgress?.duration ?? 0,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
