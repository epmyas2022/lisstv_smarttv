import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class NextEpisodeBanner extends StatelessWidget {
  const NextEpisodeBanner({
    super.key,
    required this.nextTitle,
    required this.onPlayNext,
    this.countdownSeconds,
    this.totalCountdownSeconds = 10,
    this.onCancelAutoPlay,
    this.focusNode,
    this.onMoveDown,
  });

  final String nextTitle;
  final VoidCallback onPlayNext;
  final int? countdownSeconds;
  final int totalCountdownSeconds;
  final VoidCallback? onCancelAutoPlay;
  final FocusNode? focusNode;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    final isCountingDown = countdownSeconds != null && countdownSeconds! > 0;
    final progress = isCountingDown && totalCountdownSeconds > 0
        ? (countdownSeconds! / totalCountdownSeconds).clamp(0.0, 1.0)
        : 1.0;

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.arrowDown &&
            onMoveDown != null) {
          onMoveDown!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          TvFocusable(
            focusNode: focusNode,
            autofocus: true,
            ensureVisible: false,
            onSelect: onPlayNext,
            focusBorderColor: AppColors.textPrimary,
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            child: Container(
              width: 360,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.brand.withValues(alpha: 0.65),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (isCountingDown)
                          SizedBox(
                            width: 46,
                            height: 46,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeWidth: 3,
                              backgroundColor: const Color(0x33FFFFFF),
                              color: AppColors.brand,
                            ),
                          ),
                        Container(
                          width: isCountingDown ? 36 : 44,
                          height: isCountingDown ? 36 : 44,
                          decoration: const BoxDecoration(
                            color: AppColors.brand,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.skip_next_rounded,
                            color: AppColors.textPrimary,
                            size: 24,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isCountingDown
                              ? 'SIGUIENTE EN ${countdownSeconds}s'
                              : 'SIGUIENTE EPISODIO',
                          style: const TextStyle(
                            color: AppColors.brand,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          nextTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (isCountingDown && onCancelAutoPlay != null) ...[
            const SizedBox(height: 10),
            TvFocusable(
              ensureVisible: false,
              focusScale: 1.04,
              onSelect: onCancelAutoPlay,
              focusBorderColor: AppColors.textPrimary,
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.surfaceBorder),
                ),
                child: const Text(
                  'Cancelar reproducción automática',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
