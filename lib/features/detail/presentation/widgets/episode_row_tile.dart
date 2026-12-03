import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';

class EpisodeRowTile extends StatefulWidget {
  const EpisodeRowTile({
    super.key,
    required this.episode,
    required this.onSelect,
    this.seasonNumber,
    this.fallbackImage,
    this.progress = 0,
  });

  final Episode episode;
  final VoidCallback onSelect;
  final String? seasonNumber;
  final String? fallbackImage;
  final double progress;

  @override
  State<EpisodeRowTile> createState() => _EpisodeRowTileState();
}

class _EpisodeRowTileState extends State<EpisodeRowTile> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ep = widget.episode;
    final rawThumb =
        ep.image.isNotEmpty ? ep.image : (widget.fallbackImage ?? '');
    final thumbUrl = UrlResolver.resolve(rawThumb);
    final seasonTag = widget.seasonNumber != null
        ? 'T${widget.seasonNumber} · E${ep.numberEpisode}'
        : 'E${ep.numberEpisode}';

    return TvFocusable(
      onSelect: widget.onSelect,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      focusScale: 1.02,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: _focused ? const Color(0xFF1E222B) : const Color(0xFF111318),
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(
            color: _focused ? Colors.white : const Color(0x14FFFFFF),
            width: _focused ? 2.0 : 1.0,
          ),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x33FFFFFF),
                    blurRadius: 24,
                    spreadRadius: 0,
                  ),
                  BoxShadow(
                    color: Color(0x80000000),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 36,
              child: Text(
                ep.numberEpisode,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _focused
                      ? AppColors.textPrimary
                      : const Color(0x66FFFFFF),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
            const SizedBox(width: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 224,
                height: 126,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedScale(
                      scale: _focused ? 1.05 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      child: thumbUrl.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: thumbUrl,
                              fit: BoxFit.cover,
                              memCacheWidth: 400,
                              fadeInDuration: const Duration(milliseconds: 120),
                              fadeOutDuration: Duration.zero,
                              errorWidget: (_, _, _) => const ColoredBox(
                                color: AppColors.surfaceHover,
                              ),
                            )
                          : const ColoredBox(color: AppColors.surfaceHover),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withValues(
                              alpha: _focused ? 0.35 : 0.55,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: _focused ? 48 : 42,
                        height: _focused ? 48 : 42,
                        decoration: BoxDecoration(
                          color: _focused
                              ? Colors.white
                              : Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _focused
                                ? Colors.white
                                : const Color(0x80FFFFFF),
                            width: 1.5,
                          ),
                          boxShadow: _focused
                              ? const [
                                  BoxShadow(
                                    color: Color(0x66FFFFFF),
                                    blurRadius: 16,
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          color: _focused
                              ? AppColors.background
                              : AppColors.textPrimary,
                          size: _focused ? 28 : 24,
                        ),
                      ),
                    ),
                    if (widget.progress > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: SizedBox(
                          height: 4,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              const ColoredBox(color: Color(0x55000000)),
                              FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: widget.progress.clamp(0.0, 1.0),
                                child: const ColoredBox(color: AppColors.brand),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 24),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          ep.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 17,
                            fontWeight:
                                _focused ? FontWeight.w800 : FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (widget.progress > 0) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brand.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppColors.brand.withValues(alpha: 0.6),
                            ),
                          ),
                          child: const Text(
                            'EN CURSO',
                            style: TextStyle(
                              color: AppColors.brand,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _focused
                              ? AppColors.brand
                              : const Color(0x16FFFFFF),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          seasonTag,
                          style: TextStyle(
                            color: _focused
                                ? AppColors.textPrimary
                                : const Color(0xB3FFFFFF),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (ep.caption.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      ep.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _focused
                            ? const Color(0xD9FFFFFF)
                            : const Color(0x99FFFFFF),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
