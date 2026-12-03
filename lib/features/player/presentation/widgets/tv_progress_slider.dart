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
    this.bufferedSeconds = 0,
    this.endsAtLabel,
    this.focusNode,
    this.onMoveUp,
    this.onMoveDown,
  });

  final double positionSeconds;
  final double durationSeconds;
  final double bufferedSeconds;
  final String? endsAtLabel;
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
    final bufferedRatio = widget.durationSeconds > 0
        ? (widget.bufferedSeconds / widget.durationSeconds).clamp(ratio, 1.0)
        : 0.0;
    final remainingSeconds = widget.durationSeconds > 0
        ? (widget.durationSeconds - widget.positionSeconds)
            .clamp(0.0, widget.durationSeconds)
        : 0.0;
    final hasEndsAt =
        widget.endsAtLabel != null && widget.endsAtLabel!.isNotEmpty;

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
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bufferedRatio > ratio)
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: bufferedRatio,
                      child: const ColoredBox(color: Color(0x66FFFFFF)),
                    ),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: ratio,
                    child: const ColoredBox(color: AppColors.brand),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                MediaFormatters.formatTime(widget.positionSeconds),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Expanded(
                child: hasEndsAt
                    ? Text(
                        widget.endsAtLabel!,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Text(
                widget.durationSeconds > 0
                    ? '-${MediaFormatters.formatTime(remainingSeconds)}  /  ${MediaFormatters.formatTime(widget.durationSeconds)}'
                    : MediaFormatters.formatTime(widget.durationSeconds),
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
