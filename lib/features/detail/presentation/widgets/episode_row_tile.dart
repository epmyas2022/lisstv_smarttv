import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';

class EpisodeRowTile extends StatelessWidget {
  const EpisodeRowTile({
    super.key,
    required this.episode,
    required this.onSelect,
  });

  final Episode episode;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      onSelect: onSelect,
      focusScale: 1.02,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 190,
                height: 108,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (episode.image.isNotEmpty)
                      CachedNetworkImage(
                        imageUrl: episode.image,
                        fit: BoxFit.cover,
                        memCacheWidth: 320,
                        fadeInDuration: const Duration(milliseconds: 100),
                        fadeOutDuration: Duration.zero,
                        errorWidget: (_, _, _) => const ColoredBox(
                          color: AppColors.surfaceHover,
                        ),
                      )
                    else
                      const ColoredBox(color: AppColors.surfaceHover),
                    Center(
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: AppColors.textPrimary,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Episodio ${episode.numberEpisode}',
                    style: const TextStyle(
                      color: AppColors.brand,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    episode.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (episode.caption.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      episode.caption,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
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
