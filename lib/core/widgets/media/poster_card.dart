import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/media/rating_badge.dart';

class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.title,
    required this.imageUrl,
    this.year,
    this.rating,
    this.onSelect,
    this.onSecondaryAction,
    this.focusNode,
    this.autofocus = false,
  });

  final String title;
  final String imageUrl;
  final String? year;
  final String? rating;
  final VoidCallback? onSelect;
  final VoidCallback? onSecondaryAction;
  final FocusNode? focusNode;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final cleanTitle = MediaFormatters.cleanTitle(title);
    final cleanYear = MediaFormatters.cleanYear(year);
    final cleanRating = MediaFormatters.cleanRating(rating);
    final resolvedImage = UrlResolver.resolve(imageUrl);

    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      onSelect: onSelect,
      onLongPress: onSecondaryAction,
      child: AspectRatio(
        aspectRatio: 2 / 3,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (resolvedImage.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: resolvedImage,
                  fit: BoxFit.cover,
                  memCacheWidth: 280,
                  fadeInDuration: const Duration(milliseconds: 100),
                  fadeOutDuration: Duration.zero,
                  placeholder: (_, _) => const ColoredBox(
                    color: AppColors.surfaceHover,
                  ),
                  errorWidget: (_, _, _) => _PosterFallback(title: cleanTitle),
                )
              else
                _PosterFallback(title: cleanTitle),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      AppColors.background,
                      Color(0x99090A0C),
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.35, 0.72],
                  ),
                ),
              ),
              if (cleanRating.isNotEmpty)
                Positioned(
                  top: 10,
                  right: 10,
                  child: RatingBadge(rating: cleanRating),
                ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      cleanTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            shadows: const [
                              Shadow(
                                color: Color(0xCC000000),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                    ),
                    if (cleanYear.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        cleanYear,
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
          ),
        ),
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceHover,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Image.asset(
        'assets/images/logo.png',
        width: 72,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ),
    );
  }
}
