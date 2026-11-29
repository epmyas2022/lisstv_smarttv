import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';

class TvFocusable extends StatefulWidget {
  const TvFocusable({
    super.key,
    required this.child,
    this.onSelect,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.focusScale = 1.05,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.focusBorderColor = AppColors.brand,
    this.focusBorderWidth = 2.5,
    this.onFocusChange,
    this.ensureVisible = true,
  });

  final Widget child;
  final VoidCallback? onSelect;
  final VoidCallback? onLongPress;
  final FocusNode? focusNode;
  final bool autofocus;
  final double focusScale;
  final BorderRadius borderRadius;
  final Color focusBorderColor;
  final double focusBorderWidth;
  final ValueChanged<bool>? onFocusChange;
  final bool ensureVisible;

  @override
  State<TvFocusable> createState() => _TvFocusableState();
}

class _TvFocusableState extends State<TvFocusable> {
  bool _focused = false;

  bool _isSelectKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (_isSelectKey(event.logicalKey) && widget.onSelect != null) {
      widget.onSelect!();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.contextMenu &&
        widget.onLongPress != null) {
      widget.onLongPress!();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _handleFocusChange(bool focused) {
    if (_focused == focused) return;
    setState(() => _focused = focused);
    widget.onFocusChange?.call(focused);
    if (focused && widget.ensureVisible && mounted) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.5,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onFocusChange: _handleFocusChange,
        onKeyEvent: _handleKeyEvent,
        child: GestureDetector(
          onTap: widget.onSelect,
          onLongPress: widget.onLongPress,
          child: AnimatedScale(
            scale: _focused ? widget.focusScale : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOutCubic,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: widget.borderRadius,
                border: Border.all(
                  color: _focused ? widget.focusBorderColor : Colors.transparent,
                  width: widget.focusBorderWidth,
                ),
              ),
              child: ClipRRect(
                borderRadius: widget.borderRadius,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
