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
    this.onActionFocused,
  });

  final MediaDetail detail;
  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback onBack;
  final VoidCallback? onActionFocused;

  @override
  Widget build(BuildContext context) {
    final poster = UrlResolver.resolve(detail.image);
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
                  alignment: Alignment.topCenter,
                  memCacheWidth: 1280,
                  fadeInDuration: const Duration(milliseconds: 140),
                  fadeOutDuration: Duration.zero,
                  errorWidget: (_, _, _) => const ColoredBox(
                    color: AppColors.surface,
                  ),
                )
              : const ColoredBox(color: AppColors.surface),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppColors.background,
                  Color(0xA6090A0C),
                  Color(0x33090A0C),
                  Color(0xB3090A0C),
                ],
                stops: [0.0, 0.42, 0.78, 1.0],
              ),
            ),
          ),
        ),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xF5090A0C),
                  Color(0xB3090A0C),
                  Colors.transparent,
                ],
                stops: [0.0, 0.55, 0.9],
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: detail.isSerie ? 480 : 460),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppConfig.tvOverscanHorizontal,
              detail.isSerie ? 76 : 56,
              AppConfig.tvOverscanHorizontal,
              32,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (poster.isNotEmpty) ...[
                    Container(
                      width: 185,
                      height: 278,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0x26FFFFFF),
                          width: 1.2,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xCC000000),
                            blurRadius: 32,
                            offset: Offset(0, 14),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(13),
                        child: CachedNetworkImage(
                          imageUrl: poster,
                          fit: BoxFit.cover,
                          memCacheWidth: 320,
                          fadeInDuration: const Duration(milliseconds: 120),
                          fadeOutDuration: Duration.zero,
                          errorWidget: (_, _, _) => const ColoredBox(
                            color: AppColors.surfaceHover,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 32),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          MediaFormatters.cleanTitle(detail.title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                        const SizedBox(height: 12),
                        DetailMetaChips(detail: detail),
                        if (detail.caption != null &&
                            detail.caption!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            detail.caption!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                        const SizedBox(height: 20),
                        DetailActionBar(
                          isFavorite: isFavorite,
                          playLabel: detail.isSerie
                              ? 'Ver episodio 1'
                              : 'Reproducir',
                          onPlay: onPlay,
                          onToggleFavorite: onToggleFavorite,
                          onBack: onBack,
                          onActionFocused: onActionFocused,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
