import 'package:cached_network_image/cached_network_image.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/media/rating_badge.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/hero/hero_action_buttons.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/hero/hero_metadata_row.dart';
import 'package:material_ui/material_ui.dart';

class HomeHeroData {
  const HomeHeroData({
    required this.link,
    required this.title,
    required this.image,
    required this.isSerie,
    this.backgroundImage,
    this.rating,
    this.year,
    this.duration,
    this.caption,
    this.tags = const [],
    this.provider,
    this.context,
  });

  final String link;
  final String title;
  final String image;
  final bool isSerie;
  final String? backgroundImage;
  final String? rating;
  final String? year;
  final String? duration;
  final String? caption;
  final List<String> tags;
  final String? provider;
  final Map<String, dynamic>? context;
}

class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.movie,
    required this.onPlay,
    required this.onMoreInfo,
    this.totalSlides = 1,
    this.currentSlideIndex = 0,
    this.onNextSlide,
    this.playFocusNode,
    this.onHeroFocused,
    this.onMoveUp,
    this.onMoveDown,
  });

  final HomeHeroData movie;
  final VoidCallback onPlay;
  final VoidCallback onMoreInfo;
  final int totalSlides;
  final int currentSlideIndex;
  final VoidCallback? onNextSlide;
  final FocusNode? playFocusNode;
  final VoidCallback? onHeroFocused;
  final bool Function()? onMoveUp;
  final bool Function()? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenHeight * 0.68).clamp(450.0, 560.0);

    final backdrop = UrlResolver.resolve(
      (movie.backgroundImage != null && movie.backgroundImage!.isNotEmpty)
          ? movie.backgroundImage
          : movie.image,
    );
    final rating = MediaFormatters.cleanRating(movie.rating);
    final title = MediaFormatters.cleanTitle(movie.title);

    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: SizedBox.expand(
              key: ValueKey('${movie.link}|$backdrop'),
              child: backdrop.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: backdrop,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      memCacheWidth: 1280,
                      fadeInDuration: const Duration(milliseconds: 150),
                      fadeOutDuration: Duration.zero,
                      errorWidget: (_, _, _) => const ColoredBox(
                        color: AppColors.surface,
                      ),
                    )
                  : const ColoredBox(color: AppColors.surface),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppColors.background,
                  Color(0x99090A0C),
                  Color(0x66090A0C),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xF2090A0C), Color(0xA6090A0C), Colors.transparent],
                stops: [0.0, 0.5, 0.85],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppConfig.tvOverscanHorizontal,
              124,
              180,
              28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brand.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: AppColors.brand.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Text(
                        'DESTACADO',
                        style: TextStyle(
                          color: AppColors.brand,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    if (rating.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      RatingBadge(rating: rating),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    fontSize: 42,
                    height: 1.08,
                    letterSpacing: -1.0,
                    shadows: const [
                      Shadow(
                        color: Color(0xB3000000),
                        blurRadius: 18,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                HeroMetadataRow(
                  isSerie: movie.isSerie,
                  year: MediaFormatters.cleanYear(movie.year),
                  duration: movie.duration,
                  tags: movie.tags,
                ),
                if (movie.caption != null && movie.caption!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: 620,
                    child: Text(
                      movie.caption!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: const Color(0xD9FFFFFF),
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                HeroActionButtons(
                  playFocusNode: playFocusNode,
                  onFocusChange: (focused) {
                    if (focused) onHeroFocused?.call();
                  },
                  onMoveUp: onMoveUp,
                  onMoveDown: onMoveDown,
                  onPlay: onPlay,
                  onMoreInfo: onMoreInfo,
                  onNextSlide: totalSlides > 1 ? onNextSlide : null,
                ),
              ],
            ),
          ),
          if (totalSlides > 1)
            Positioned(
              right: AppConfig.tvOverscanHorizontal,
              bottom: 34,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < totalSlides; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: i == currentSlideIndex ? 26 : 8,
                      height: 4,
                      decoration: BoxDecoration(
                        color: i == currentSlideIndex
                            ? AppColors.brand
                            : const Color(0x55FFFFFF),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
