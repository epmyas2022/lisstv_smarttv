import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/detail_action_bar.dart';
import 'package:lisstv_smarttv/features/detail/presentation/widgets/detail_meta_chips.dart';

class DetailHeroBackdrop extends StatelessWidget {
  const DetailHeroBackdrop({
    super.key,
    required this.detail,
    required this.isFavorite,
    required this.onPlay,
    required this.onToggleFavorite,
    required this.onBack,
    this.playLabel,
    this.resumeProgress,
    this.resumeRemainingLabel,
    this.onActionFocused,
  });

  final MediaDetail detail;
  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback onBack;
  final String? playLabel;
  final double? resumeProgress;
  final String? resumeRemainingLabel;
  final VoidCallback? onActionFocused;

  @override
  Widget build(BuildContext context) {
    final backdrop = UrlResolver.resolve(
      (detail.backgroundImage != null && detail.backgroundImage!.isNotEmpty)
          ? detail.backgroundImage
          : detail.image,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: backdrop.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: backdrop,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0.35, -0.25),
                  memCacheWidth: 1280,
                  fadeInDuration: const Duration(milliseconds: 160),
                  fadeOutDuration: Duration.zero,
                  errorWidget: (_, _, _) => const ColoredBox(
                    color: AppColors.surface,
                  ),
                )
              : const ColoredBox(color: AppColors.surface),
        ),
        // Bottom-to-top cinematic fade into page background
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppColors.background,
                  Color(0xD9090A0C),
                  Color(0x38090A0C),
                  Color(0x8C090A0C),
                ],
                stops: [0.0, 0.28, 0.72, 1.0],
              ),
            ),
          ),
        ),
        // Left-to-right Netflix-style reading vignette leaving artwork bright on the right
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFA090A0C),
                  Color(0xD9090A0C),
                  Color(0x52090A0C),
                  Colors.transparent,
                ],
                stops: [0.0, 0.36, 0.62, 0.92],
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: detail.isSerie ? 440 : 480),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppConfig.tvOverscanHorizontal,
              detail.isSerie ? 64 : 84,
              AppConfig.tvOverscanHorizontal,
              34,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 4,
                          height: 15,
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(2),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x99E50914),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          detail.isSerie ? 'SERIE' : 'PELÍCULA',
                          style: const TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      MediaFormatters.cleanTitle(detail.title),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontSize: 44,
                        shadows: const [
                          Shadow(
                            color: Color(0xB3000000),
                            blurRadius: 18,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    DetailMetaChips(detail: detail),
                    if (detail.caption != null &&
                        detail.caption!.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      Text(
                        detail.caption!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                              color: const Color(0xD9FFFFFF),
                              fontSize: 15.5,
                              height: 1.5,
                            ),
                      ),
                    ],
                    if (resumeProgress != null && resumeProgress! > 0) ...[
                      const SizedBox(height: 18),
                      SizedBox(
                        width: 340,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: SizedBox(
                                height: 4,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    const ColoredBox(color: Color(0x38FFFFFF)),
                                    FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor:
                                          resumeProgress!.clamp(0.0, 1.0),
                                      child: const ColoredBox(
                                        color: AppColors.brand,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (resumeRemainingLabel != null &&
                                resumeRemainingLabel!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                resumeRemainingLabel!,
                                style: const TextStyle(
                                  color: Color(0xCCFFFFFF),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    DetailActionBar(
                      isFavorite: isFavorite,
                      playLabel: playLabel ??
                          (detail.isSerie ? 'Ver episodio 1' : 'Reproducir'),
                      onPlay: onPlay,
                      onToggleFavorite: onToggleFavorite,
                      onBack: onBack,
                      onActionFocused: onActionFocused,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
