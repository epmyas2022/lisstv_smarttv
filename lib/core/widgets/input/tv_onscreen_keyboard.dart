import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:material_ui/material_ui.dart';

class TvOnscreenKeyboard extends StatefulWidget {
  const TvOnscreenKeyboard({
    super.key,
    required this.onChar,
    required this.onBackspace,
    required this.onClear,
    required this.onSubmit,
    this.submitLabel = 'Listo',
    this.isEmail = false,
    this.compact = false,
    this.firstKeyFocusNode,
    this.onMoveUpFromTopRow,
    this.onMoveRightFromEnd,
  });

  final ValueChanged<String> onChar;
  final VoidCallback onBackspace;
  final VoidCallback onClear;
  final VoidCallback onSubmit;
  final String submitLabel;
  final bool isEmail;
  final bool compact;
  final FocusNode? firstKeyFocusNode;
  final VoidCallback? onMoveUpFromTopRow;
  final VoidCallback? onMoveRightFromEnd;

  @override
  State<TvOnscreenKeyboard> createState() => _TvOnscreenKeyboardState();
}

class _TvOnscreenKeyboardState extends State<TvOnscreenKeyboard> {
  bool _uppercase = false;
  bool _symbols = false;

  static const _compactAlpha = [
    ['a', 'b', 'c', 'd', 'e', 'f'],
    ['g', 'h', 'i', 'j', 'k', 'l'],
    ['m', 'n', 'ñ', 'o', 'p', 'q'],
    ['r', 's', 't', 'u', 'v', 'w'],
    ['x', 'y', 'z', '1', '2', '3'],
    ['4', '5', '6', '7', '8', '9'],
  ];

  static const _fullAlpha = [
    ['q', 'w', 'e', 'r', 't', 'y', 'u', 'i', 'o', 'p'],
    ['a', 's', 'd', 'f', 'g', 'h', 'j', 'k', 'l', 'ñ'],
    ['z', 'x', 'c', 'v', 'b', 'n', 'm', '.', '-', '_'],
  ];

  static const _fullSymbols = [
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0'],
    ['@', '#', '\$', '%', '&', '*', '(', ')', '-', '_'],
    ['.', ',', '!', '?', '/', ':', ';', '+', '=', '!'],
  ];

  List<List<String>> get _rows {
    if (widget.compact) {
      return _compactAlpha;
    }
    final base = _symbols ? _fullSymbols : _fullAlpha;
    if (!_symbols && _uppercase) {
      return [
        for (final row in base) [for (final k in row) k.toUpperCase()],
      ];
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final keyHeight = widget.compact ? 38.0 : 40.0;

    return Container(
      padding: EdgeInsets.all(widget.compact ? 10 : 14),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: FocusTraversalGroup(
        policy: ReadingOrderTraversalPolicy(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              Row(
                children: [
                  for (var c = 0; c < rows[r].length; c++) ...[
                    Expanded(
                      child: _KeyTile(
                        focusNode: r == 0 && c == 0
                            ? widget.firstKeyFocusNode
                            : null,
                        label: rows[r][c],
                        height: keyHeight,
                        onSelect: () => widget.onChar(rows[r][c]),
                        onMoveUp: r == 0 ? widget.onMoveUpFromTopRow : null,
                        onMoveRight: c == rows[r].length - 1
                            ? widget.onMoveRightFromEnd
                            : null,
                      ),
                    ),
                    if (c < rows[r].length - 1) const SizedBox(width: 5),
                  ],
                ],
              ),
              const SizedBox(height: 5),
            ],
            const SizedBox(height: 3),
            if (widget.compact)
              _buildCompactActions(keyHeight)
            else
              _buildFullActions(keyHeight),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactActions(double keyHeight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _KeyTile(
                label: '0',
                height: keyHeight,
                onSelect: () => widget.onChar('0'),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              flex: 3,
              child: _KeyTile(
                label: 'Espacio',
                height: keyHeight,
                secondary: true,
                onSelect: () => widget.onChar(' '),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              flex: 2,
              child: _KeyTile(
                icon: Icons.backspace_outlined,
                height: keyHeight,
                secondary: true,
                onSelect: widget.onBackspace,
                onMoveRight: widget.onMoveRightFromEnd,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _KeyTile(
                label: 'Limpiar',
                height: keyHeight,
                secondary: true,
                onSelect: widget.onClear,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _KeyTile(
                label: widget.submitLabel,
                height: keyHeight,
                primary: true,
                onSelect: widget.onSubmit,
                onMoveRight: widget.onMoveRightFromEnd,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFullActions(double keyHeight) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              flex: 2,
              child: _KeyTile(
                label: _symbols ? 'ABC' : '123',
                height: keyHeight,
                secondary: true,
                active: _symbols,
                onSelect: () => setState(() => _symbols = !_symbols),
              ),
            ),
            const SizedBox(width: 5),
            if (!_symbols) ...[
              Expanded(
                flex: 2,
                child: _KeyTile(
                  label: _uppercase ? '⇧ MAY' : '⇧ min',
                  height: keyHeight,
                  secondary: true,
                  active: _uppercase,
                  onSelect: () => setState(() => _uppercase = !_uppercase),
                ),
              ),
              const SizedBox(width: 5),
            ],
            if (widget.isEmail) ...[
              Expanded(
                flex: 2,
                child: _KeyTile(
                  label: '@',
                  height: keyHeight,
                  secondary: true,
                  onSelect: () => widget.onChar('@'),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                flex: 2,
                child: _KeyTile(
                  label: '.com',
                  height: keyHeight,
                  secondary: true,
                  onSelect: () => widget.onChar('.com'),
                ),
              ),
              const SizedBox(width: 5),
            ] else ...[
              Expanded(
                flex: 4,
                child: _KeyTile(
                  label: 'Espacio',
                  height: keyHeight,
                  secondary: true,
                  onSelect: () => widget.onChar(' '),
                ),
              ),
              const SizedBox(width: 5),
            ],
            Expanded(
              flex: 2,
              child: _KeyTile(
                icon: Icons.backspace_outlined,
                height: keyHeight,
                secondary: true,
                onSelect: widget.onBackspace,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: _KeyTile(
                label: 'Limpiar',
                height: keyHeight,
                secondary: true,
                onSelect: widget.onClear,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 2,
              child: _KeyTile(
                label: widget.submitLabel,
                height: keyHeight,
                primary: true,
                onSelect: widget.onSubmit,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KeyTile extends StatelessWidget {
  const _KeyTile({
    this.label,
    this.icon,
    required this.height,
    required this.onSelect,
    this.primary = false,
    this.secondary = false,
    this.active = false,
    this.focusNode,
    this.onMoveUp,
    this.onMoveRight,
  });

  final String? label;
  final IconData? icon;
  final double height;
  final VoidCallback onSelect;
  final bool primary;
  final bool secondary;
  final bool active;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveRight;

  @override
  Widget build(BuildContext context) {
    final bgColor = primary
        ? AppColors.brand
        : active
            ? AppColors.brand.withValues(alpha: 0.28)
            : secondary
                ? const Color(0x20FFFFFF)
                : const Color(0x14FFFFFF);

    Widget tile = TvFocusable(
      focusNode: focusNode,
      ensureVisible: false,
      focusScale: 1.06,
      focusBorderColor: primary ? AppColors.textPrimary : AppColors.brand,
      focusBorderWidth: 2.0,
      borderRadius: const BorderRadius.all(Radius.circular(8)),
      onSelect: onSelect,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.brand : const Color(0x18FFFFFF),
          ),
        ),
        child: icon != null
            ? Icon(icon, size: 17, color: AppColors.textPrimary)
            : Text(
                label ?? '',
                maxLines: 1,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontSize: primary || secondary ? 12 : 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
              ),
      ),
    );

    if (onMoveUp != null || onMoveRight != null) {
      tile = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
              onMoveUp != null) {
            onMoveUp!();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
              onMoveRight != null) {
            onMoveRight!();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: tile,
      );
    }

    return tile;
  }
}
