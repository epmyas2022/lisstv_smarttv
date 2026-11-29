import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/continue_watching/continue_progress_bar.dart';

class PanoramicContinueCard extends StatelessWidget {
  const PanoramicContinueCard({
    super.key,
    required this.item,
    required this.onPlay,
    required this.onRemove,
    this.onOpenDetail,
    this.focusNode,
  });

  final ContinueWatchingItem item;
  final VoidCallback onPlay;
  final VoidCallback onRemove;
  final VoidCallback? onOpenDetail;
  final FocusNode? focusNode;

  void _showContextMenu(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.surfaceBorder),
        ),
        child: SizedBox(
          width: 360,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  MediaFormatters.cleanTitle(item.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                _ContextActionTile(
                  autofocus: true,
                  icon: Icons.play_arrow_rounded,
                  label: 'Reanudar reproducción',
                  onSelect: () {
                    Navigator.of(context).pop();
                    onPlay();
                  },
                ),
                if (onOpenDetail != null) ...[
                  const SizedBox(height: 8),
                  _ContextActionTile(
                    icon: Icons.info_outline_rounded,
                    label: 'Ver detalles',
                    onSelect: () {
                      Navigator.of(context).pop();
                      onOpenDetail!();
                    },
                  ),
                ],
                const SizedBox(height: 8),
                _ContextActionTile(
                  icon: Icons.delete_outline_rounded,
                  label: 'Quitar de Continuar viendo',
                  destructive: true,
                  onSelect: () {
                    Navigator.of(context).pop();
                    onRemove();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pct = (item.progress * 100).round();
    final imageUrl = UrlResolver.resolve(
      (item.backgroundImage != null && item.backgroundImage!.isNotEmpty)
          ? item.backgroundImage
          : item.image,
    );

    return SizedBox(
      width: 340,
      child: TvFocusable(
        focusNode: focusNode,
        onSelect: onPlay,
        onLongPress: () => _showContextMenu(context),
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF101216),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    memCacheWidth: 480,
                    fadeInDuration: const Duration(milliseconds: 100),
                    fadeOutDuration: Duration.zero,
                    placeholder: (_, _) => const ColoredBox(
                      color: AppColors.surfaceHover,
                    ),
                    errorWidget: (_, _, _) => const ColoredBox(
                      color: AppColors.surfaceHover,
                    ),
                  )
                else
                  const ColoredBox(color: AppColors.surfaceHover),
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
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(
                    children: [
                      _PillBadge(label: item.isSerie ? 'SERIE' : 'PELÍCULA'),
                      if (pct > 0) ...[
                        const SizedBox(width: 6),
                        _PillBadge(label: '$pct%', accentDot: true),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        MediaFormatters.cleanTitle(item.title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: AppColors.brand,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              MediaFormatters.formatRemaining(
                                item.remainingSeconds,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            MediaFormatters.formatTime(item.currentTime),
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ContinueProgressBar(progress: item.progress),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.label, this.accentDot = false});

  final String label;
  final bool accentDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (accentDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContextActionTile extends StatelessWidget {
  const _ContextActionTile({
    required this.icon,
    required this.label,
    required this.onSelect,
    this.autofocus = false,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onSelect;
  final bool autofocus;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: autofocus,
      onSelect: onSelect,
      focusScale: 1.02,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: AppColors.surfaceHover,
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: destructive ? AppColors.brand : AppColors.textPrimary,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                color: destructive ? AppColors.brand : AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
