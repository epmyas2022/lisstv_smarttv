import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';
import 'package:material_ui/material_ui.dart';

class PlayerEpisodesDrawer extends StatefulWidget {
  const PlayerEpisodesDrawer({
    super.key,
    required this.seriesTitle,
    required this.seasons,
    required this.currentEpisodeLink,
    required this.loading,
    this.fallbackImageUrl,
    this.error,
    required this.onSelectEpisode,
    required this.onClose,
    this.onRetry,
  });

  final String seriesTitle;
  final List<Season> seasons;
  final String currentEpisodeLink;
  final bool loading;
  final String? fallbackImageUrl;
  final String? error;
  final ValueChanged<Episode> onSelectEpisode;
  final VoidCallback onClose;
  final VoidCallback? onRetry;

  @override
  State<PlayerEpisodesDrawer> createState() => _PlayerEpisodesDrawerState();
}

class _PlayerEpisodesDrawerState extends State<PlayerEpisodesDrawer> {
  int _selectedSeasonIndex = 0;

  @override
  void initState() {
    super.initState();
    _selectedSeasonIndex = _findInitialSeasonIndex();
  }

  @override
  void didUpdateWidget(covariant PlayerEpisodesDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seasons != widget.seasons ||
        oldWidget.currentEpisodeLink != widget.currentEpisodeLink) {
      _selectedSeasonIndex = _findInitialSeasonIndex();
    }
  }

  int _findInitialSeasonIndex() {
    for (var i = 0; i < widget.seasons.length; i++) {
      final hasCurrent = widget.seasons[i].episodes
          .any((ep) => ep.link == widget.currentEpisodeLink);
      if (hasCurrent) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final safeSeasonIdx = widget.seasons.isEmpty
        ? 0
        : _selectedSeasonIndex.clamp(0, widget.seasons.length - 1);
    final activeSeason =
        widget.seasons.isNotEmpty ? widget.seasons[safeSeasonIdx] : null;
    final hasCurrentInSeason = activeSeason != null &&
        activeSeason.episodes
            .any((e) => e.link == widget.currentEpisodeLink);

    return FocusScope(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.escape ||
                event.logicalKey == LogicalKeyboardKey.goBack)) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x55000000),
                    Color(0xCC090A0C),
                    Color(0xFA090A0C),
                  ],
                  stops: [0.0, 0.42, 0.72],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppConfig.tvOverscanHorizontal,
                22,
                AppConfig.tvOverscanHorizontal,
                AppConfig.tvOverscanVertical,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 3,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: AppColors.brand,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Text(
                                  'EPISODIOS',
                                  style: TextStyle(
                                    color: AppColors.brand,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.seriesTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      TvFocusable(
                        ensureVisible: false,
                        focusScale: 1.08,
                        focusBorderColor: Colors.white,
                        borderRadius:
                            const BorderRadius.all(Radius.circular(999)),
                        onSelect: widget.onClose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x22FFFFFF),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0x33FFFFFF)),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.close_rounded,
                                color: AppColors.textPrimary,
                                size: 18,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Cerrar',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!widget.loading &&
                      widget.error == null &&
                      widget.seasons.length > 1) ...[
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < widget.seasons.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            _SeasonPill(
                              label: 'Temporada ${widget.seasons[i].season}',
                              selected: i == safeSeasonIdx,
                              onSelect: () =>
                                  setState(() => _selectedSeasonIndex = i),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (widget.loading)
                    const SizedBox(
                      height: 220,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(color: AppColors.brand),
                            SizedBox(height: 14),
                            Text(
                              'Cargando episodios...',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (widget.error != null)
                    SizedBox(
                      height: 200,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                              ),
                            ),
                            if (widget.onRetry != null) ...[
                              const SizedBox(height: 16),
                              TvFocusable(
                                autofocus: true,
                                ensureVisible: false,
                                onSelect: widget.onRetry,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 10,
                                  ),
                                  color: AppColors.brand,
                                  child: const Text(
                                    'Reintentar',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  else if (activeSeason == null || activeSeason.episodes.isEmpty)
                    const SizedBox(
                      height: 180,
                      child: Center(
                        child: Text(
                          'No hay episodios disponibles.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    )
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 12,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0;
                              i < activeSeason.episodes.length;
                              i++) ...[
                            if (i > 0) const SizedBox(width: 18),
                            _NetflixEpisodeCard(
                              episode: activeSeason.episodes[i],
                              seasonNumber: activeSeason.season,
                              fallbackImageUrl: widget.fallbackImageUrl,
                              isCurrent: activeSeason.episodes[i].link ==
                                  widget.currentEpisodeLink,
                              autofocus: activeSeason.episodes[i].link ==
                                      widget.currentEpisodeLink ||
                                  (i == 0 && !hasCurrentInSeason),
                              onSelect: () => widget
                                  .onSelectEpisode(activeSeason.episodes[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SeasonPill extends StatefulWidget {
  const _SeasonPill({
    required this.label,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  State<_SeasonPill> createState() => _SeasonPillState();
}

class _SeasonPillState extends State<_SeasonPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      ensureVisible: true,
      focusScale: 1.05,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (f) {
        if (_focused != f) setState(() => _focused = f);
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: _focused
              ? Colors.white
              : (widget.selected
                  ? AppColors.brand
                  : const Color(0x22FFFFFF)),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: _focused
                ? Colors.white
                : (widget.selected
                    ? AppColors.brand
                    : const Color(0x33FFFFFF)),
          ),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            color: _focused ? AppColors.background : AppColors.textPrimary,
            fontSize: 13,
            fontWeight:
                widget.selected || _focused ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _NetflixEpisodeCard extends StatefulWidget {
  const _NetflixEpisodeCard({
    required this.episode,
    required this.seasonNumber,
    required this.isCurrent,
    required this.autofocus,
    required this.onSelect,
    this.fallbackImageUrl,
  });

  final Episode episode;
  final String seasonNumber;
  final String? fallbackImageUrl;
  final bool isCurrent;
  final bool autofocus;
  final VoidCallback onSelect;

  @override
  State<_NetflixEpisodeCard> createState() => _NetflixEpisodeCardState();
}

class _NetflixEpisodeCardState extends State<_NetflixEpisodeCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final imageUrl = UrlResolver.resolve(
      widget.episode.image.isNotEmpty
          ? widget.episode.image
          : widget.fallbackImageUrl,
    );

    return SizedBox(
      width: 276,
      child: TvFocusable(
        autofocus: widget.autofocus,
        focusScale: 1.06,
        focusBorderColor: Colors.white,
        focusBorderWidth: 2.5,
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        onFocusChange: (f) {
          if (_focused != f) setState(() => _focused = f);
        },
        onSelect: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: const Color(0xFF14171E),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isCurrent
                  ? AppColors.brand.withValues(alpha: 0.75)
                  : const Color(0x26FFFFFF),
            ),
            boxShadow: _focused
                ? const [
                    BoxShadow(
                      color: Color(0x44FFFFFF),
                      blurRadius: 20,
                    ),
                  ]
                : const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imageUrl.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: imageUrl,
                        fit: BoxFit.cover,
                        memCacheWidth: 480,
                        fadeInDuration: const Duration(milliseconds: 120),
                        placeholder: (_, _) => const ColoredBox(
                          color: Color(0xFF1A1E27),
                          child: Center(
                            child: Icon(
                              Icons.movie_outlined,
                              color: AppColors.textMuted,
                              size: 32,
                            ),
                          ),
                        ),
                        errorWidget: (_, _, _) => const _EpisodeImageFallback(),
                      )
                    else
                      const _EpisodeImageFallback(),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x55000000),
                            Colors.transparent,
                            Color(0xCC14171E),
                          ],
                          stops: [0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xB3090A0C),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0x33FFFFFF)),
                        ),
                        child: Text(
                          'T${widget.seasonNumber} · E${widget.episode.numberEpisode}',
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                    if (widget.isCurrent)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'REPRODUCIENDO',
                            style: TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    Center(
                      child: AnimatedOpacity(
                        opacity: (_focused || widget.isCurrent) ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 140),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: _focused
                                ? Colors.white
                                : const Color(0xCC090A0C),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: _focused
                                ? AppColors.background
                                : AppColors.textPrimary,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.episode.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.episode.caption.isNotEmpty
                          ? widget.episode.caption
                          : 'Episodio ${widget.episode.numberEpisode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeImageFallback extends StatelessWidget {
  const _EpisodeImageFallback();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F2430), Color(0xFF101218)],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.ondemand_video_rounded,
          color: AppColors.textMuted,
          size: 34,
        ),
      ),
    );
  }
}
