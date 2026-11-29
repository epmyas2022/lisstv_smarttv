import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class TvTextField extends StatefulWidget {
  const TvTextField({
    super.key,
    required this.label,
    required this.value,
    required this.hintText,
    required this.onActivate,
    this.obscureText = false,
    this.autofocus = false,
    this.isActive = false,
    this.focusNode,
    this.trailingIcon,
  });

  final String label;
  final String value;
  final String hintText;
  final VoidCallback onActivate;
  final bool obscureText;
  final bool autofocus;
  final bool isActive;
  final FocusNode? focusNode;
  final IconData? trailingIcon;

  @override
  State<TvTextField> createState() => _TvTextFieldState();
}

class _TvTextFieldState extends State<TvTextField> {
  bool _focused = false;

  bool _isSelectKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  @override
  Widget build(BuildContext context) {
    final highlighted = _focused || widget.isActive;
    final hasText = widget.value.isNotEmpty;
    final displayText = !hasText
        ? widget.hintText
        : (widget.obscureText ? '•' * widget.value.length : widget.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label.toUpperCase(),
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 6),
        Focus(
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          onFocusChange: (focused) => setState(() => _focused = focused),
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (_isSelectKey(event.logicalKey)) {
              widget.onActivate();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: GestureDetector(
            onTap: widget.onActivate,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: highlighted
                      ? AppColors.brand
                      : const Color(0x2EFFFFFF),
                  width: highlighted ? 2.2 : 1.0,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      displayText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 15,
                            color: hasText
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                            fontWeight:
                                hasText ? FontWeight.w500 : FontWeight.w400,
                          ),
                    ),
                  ),
                  if (widget.isActive)
                    Container(
                      width: 2,
                      height: 18,
                      margin: const EdgeInsets.only(left: 4),
                      color: AppColors.brand,
                    ),
                  if (widget.trailingIcon != null) ...[
                    const SizedBox(width: 8),
                    Icon(
                      widget.trailingIcon,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
