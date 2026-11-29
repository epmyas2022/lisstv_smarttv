import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class DetailActionBar extends StatelessWidget {
  const DetailActionBar({
    super.key,
    required this.isFavorite,
    required this.onPlay,
    required this.onToggleFavorite,
    required this.onBack,
    this.onActionFocused,
    this.playLabel = 'Reproducir',
  });

  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback onBack;
  final VoidCallback? onActionFocused;
  final String playLabel;

  static const _buttonRadius = BorderRadius.all(Radius.circular(12));

  void _handleFocus(bool focused) {
    if (focused) onActionFocused?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TvFocusable(
          autofocus: true,
          ensureVisible: false,
          onFocusChange: _handleFocus,
          onSelect: onPlay,
          focusBorderColor: AppColors.textPrimary,
          borderRadius: _buttonRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            decoration: const BoxDecoration(
              borderRadius: _buttonRadius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.brandHover, AppColors.brand],
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.textPrimary,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  playLabel,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        TvFocusable(
          ensureVisible: false,
          onFocusChange: _handleFocus,
          onSelect: onToggleFavorite,
          focusBorderColor: AppColors.textPrimary,
          borderRadius: _buttonRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: _buttonRadius,
              color: isFavorite
                  ? AppColors.brand.withValues(alpha: 0.22)
                  : const Color(0x1FFFFFFF),
              border: Border.all(
                color: isFavorite
                    ? AppColors.brand.withValues(alpha: 0.85)
                    : const Color(0x33FFFFFF),
                width: 1.2,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isFavorite
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: isFavorite ? AppColors.brand : AppColors.textPrimary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isFavorite ? 'En Mi Lista' : 'Mi Lista',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 14),
        TvFocusable(
          ensureVisible: false,
          onFocusChange: _handleFocus,
          onSelect: onBack,
          focusBorderColor: AppColors.textPrimary,
          borderRadius: _buttonRadius,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: _buttonRadius,
              color: const Color(0x1AFFFFFF),
              border: Border.all(color: const Color(0x26FFFFFF), width: 1.2),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}
