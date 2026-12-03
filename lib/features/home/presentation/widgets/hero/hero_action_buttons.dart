import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:material_ui/material_ui.dart';

class HeroActionButtons extends StatelessWidget {
  const HeroActionButtons({
    super.key,
    required this.onPlay,
    required this.onMoreInfo,
    this.onNextSlide,
    this.playFocusNode,
    this.onFocusChange,
    this.onMoveUp,
    this.onMoveDown,
  });

  final VoidCallback onPlay;
  final VoidCallback onMoreInfo;
  final VoidCallback? onNextSlide;
  final FocusNode? playFocusNode;
  final ValueChanged<bool>? onFocusChange;
  final bool Function()? onMoveUp;
  final bool Function()? onMoveDown;

  KeyEventResult _handleVerticalNav(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp && onMoveUp != null) {
      return onMoveUp!() ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
        onMoveDown != null) {
      return onMoveDown!() ? KeyEventResult.handled : KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: <Type, Action<Intent>>{
        DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
          onInvoke: (intent) {
            if (intent.direction == TraversalDirection.up && onMoveUp != null) {
              if (onMoveUp!()) return null;
            } else if (intent.direction == TraversalDirection.down &&
                onMoveDown != null) {
              if (onMoveDown!()) return null;
            }
            FocusManager.instance.primaryFocus?.focusInDirection(
              intent.direction,
            );
            return null;
          },
        ),
      },
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _handleVerticalNav,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TvFocusable(
            focusNode: playFocusNode,
            autofocus: true,
            ensureVisible: false,
            onFocusChange: onFocusChange,
            onSelect: onPlay,
            focusBorderColor: AppColors.brand,
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 13),
              decoration: const BoxDecoration(
                color: AppColors.textPrimary,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.play_arrow_rounded, color: Colors.black, size: 22),
                  SizedBox(width: 8),
                  Text(
                    'Reproducir',
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          TvFocusable(
            ensureVisible: false,
            onFocusChange: onFocusChange,
            onSelect: onMoreInfo,
            focusBorderColor: AppColors.textPrimary,
            borderRadius: const BorderRadius.all(Radius.circular(12)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
              decoration: BoxDecoration(
                color: const Color(0x22FFFFFF),
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                border: Border.all(color: const Color(0x33FFFFFF), width: 1.2),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.textPrimary,
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'Más información',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onNextSlide != null) ...[
            const SizedBox(width: 12),
            TvFocusable(
              ensureVisible: false,
              onFocusChange: onFocusChange,
              onSelect: onNextSlide,
              focusBorderColor: AppColors.textPrimary,
              borderRadius: const BorderRadius.all(Radius.circular(12)),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x22FFFFFF),
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  border: Border.all(color: const Color(0x33FFFFFF), width: 1.2),
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textPrimary,
                  size: 22,
                ),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}
