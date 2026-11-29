import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';

class TvProgressSlider extends StatefulWidget {
  const TvProgressSlider({
    super.key,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.onSeekBack,
    required this.onSeekForward,
    this.focusNode,
    this.onMoveUp,
    this.onMoveDown,
  });

  final double positionSeconds;
  final double durationSeconds;
  final VoidCallback onSeekBack;
  final VoidCallback onSeekForward;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  State<TvProgressSlider> createState() => _TvProgressSliderState();
}

class _TvProgressSliderState extends State<TvProgressSlider> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final ratio = widget.durationSeconds > 0
        ? (widget.positionSeconds / widget.durationSeconds).clamp(0.0, 1.0)
        : 0.0;

    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (focused) => setState(() => _focused = focused),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          widget.onSeekBack();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          widget.onSeekForward();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
            widget.onMoveUp != null) {
          widget.onMoveUp!();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
            widget.onMoveDown != null) {
          widget.onMoveDown!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: _focused ? 10 : 6,
            decoration: BoxDecoration(
              color: const Color(0x40FFFFFF),
              borderRadius: BorderRadius.circular(99),
              border: _focused
                  ? Border.all(color: AppColors.textPrimary, width: 1.5)
                  : null,
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                MediaFormatters.formatTime(widget.positionSeconds),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                MediaFormatters.formatTime(widget.durationSeconds),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
