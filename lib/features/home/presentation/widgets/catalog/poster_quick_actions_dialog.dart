import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:material_ui/material_ui.dart';

class PosterQuickActionsDialog extends StatelessWidget {
  const PosterQuickActionsDialog({
    super.key,
    required this.item,
    required this.isFavorite,
    required this.onOpenDetail,
    required this.onToggleFavorite,
    this.onPlay,
  });

  final MediaItem item;
  final bool isFavorite;
  final VoidCallback onOpenDetail;
  final VoidCallback onToggleFavorite;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final cleanTitle = MediaFormatters.cleanTitle(item.title);
    final cleanYear = MediaFormatters.cleanYear(item.year);
    final cleanRating = MediaFormatters.cleanRating(item.rating);
    final metaParts = [
      if (cleanYear.isNotEmpty) cleanYear,
      if (cleanRating.isNotEmpty) '★ $cleanRating',
      item.isSerie ? 'Serie' : 'Película',
    ];

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.surfaceBorder),
      ),
      child: SizedBox(
        width: 380,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                cleanTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              if (metaParts.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  metaParts.join(' · '),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (onPlay != null && !item.isSerie) ...[
                _QuickActionTile(
                  autofocus: true,
                  icon: Icons.play_arrow_rounded,
                  label: 'Reproducir ahora',
                  primary: true,
                  onSelect: () {
                    Navigator.of(context).pop();
                    onPlay!();
                  },
                ),
                const SizedBox(height: 8),
              ],
              _QuickActionTile(
                autofocus: onPlay == null || item.isSerie,
                icon: Icons.info_outline_rounded,
                label: 'Ver detalles',
                onSelect: () {
                  Navigator.of(context).pop();
                  onOpenDetail();
                },
              ),
              const SizedBox(height: 8),
              _QuickActionTile(
                icon: isFavorite
                    ? Icons.bookmark_remove_rounded
                    : Icons.bookmark_add_outlined,
                label: isFavorite ? 'Quitar de Mi Lista' : 'Agregar a Mi Lista',
                onSelect: () {
                  Navigator.of(context).pop();
                  onToggleFavorite();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onSelect,
    this.autofocus = false,
    this.primary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onSelect;
  final bool autofocus;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      focusScale: 1.03,
      onSelect: onSelect,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: primary
            ? AppColors.brand.withValues(alpha: 0.25)
            : AppColors.surfaceHover,
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: primary ? AppColors.brand : AppColors.textPrimary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: primary ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
