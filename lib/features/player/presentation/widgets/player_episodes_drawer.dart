import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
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
    this.error,
    required this.onSelectEpisode,
    required this.onClose,
    this.onRetry,
  });

  final String seriesTitle;
  final List<Season> seasons;
  final String currentEpisodeLink;
  final bool loading;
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
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(
              color: Color(0x99000000),
              child: SizedBox.expand(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 440,
              height: double.infinity,
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.96),
                border: const Border(
                  left: BorderSide(color: AppColors.surfaceBorder),
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xAA000000),
                    blurRadius: 32,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'EPISODIOS',
                              style: TextStyle(
                                color: AppColors.brand,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.seriesTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      TvFocusable(
                        ensureVisible: false,
                        focusScale: 1.06,
                        borderRadius:
                            const BorderRadius.all(Radius.circular(999)),
                        onSelect: widget.onClose,
                        child: Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0x1FFFFFFF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (widget.loading)
                    const Expanded(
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
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (widget.error != null)
                    Expanded(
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
                                    horizontal: 20,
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
                    const Expanded(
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
                  else ...[
                    if (widget.seasons.length > 1) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            for (var i = 0; i < widget.seasons.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              TvFocusable(
                                ensureVisible: true,
                                focusScale: 1.04,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(999),
                                ),
                                onSelect: () =>
                                    setState(() => _selectedSeasonIndex = i),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == safeSeasonIdx
                                        ? AppColors.brand
                                        : AppColors.surfaceHover,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    'Temporada ${widget.seasons[i].season}',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: i == safeSeasonIdx
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0;
                                i < activeSeason.episodes.length;
                                i++) ...[
                              _DrawerEpisodeTile(
                                episode: activeSeason.episodes[i],
                                isCurrent: activeSeason.episodes[i].link ==
                                    widget.currentEpisodeLink,
                                autofocus: activeSeason.episodes[i].link ==
                                        widget.currentEpisodeLink ||
                                    (i == 0 &&
                                        !activeSeason.episodes.any(
                                          (e) =>
                                              e.link ==
                                              widget.currentEpisodeLink,
                                        )),
                                onSelect: () => widget
                                    .onSelectEpisode(activeSeason.episodes[i]),
                              ),
                              if (i < activeSeason.episodes.length - 1)
                                const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DrawerEpisodeTile extends StatelessWidget {
  const _DrawerEpisodeTile({
    required this.episode,
    required this.isCurrent,
    required this.autofocus,
    required this.onSelect,
  });

  final Episode episode;
  final bool isCurrent;
  final bool autofocus;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      focusScale: 1.02,
      onSelect: onSelect,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: isCurrent
            ? AppColors.brand.withValues(alpha: 0.22)
            : AppColors.surfaceHover,
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isCurrent ? AppColors.brand : const Color(0x22FFFFFF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                episode.numberEpisode,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    episode.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (episode.caption.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      episode.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (isCurrent) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.play_arrow_rounded,
                color: AppColors.brand,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
