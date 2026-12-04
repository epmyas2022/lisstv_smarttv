import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/app/theme/app_typography.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class NavLinkItem extends StatefulWidget {
  const NavLinkItem({
    super.key,
    required this.label,
    required this.active,
    required this.onSelect,
    this.focusNode,
  });

  final String label;
  final bool active;
  final VoidCallback onSelect;
  final FocusNode? focusNode;

  @override
  State<NavLinkItem> createState() => _NavLinkItemState();
}

class _NavLinkItemState extends State<NavLinkItem> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final textColor = _focused
        ? AppColors.background
        : (widget.active
            ? AppColors.textPrimary
            : const Color(0xB3FFFFFF));

    return TvFocusable(
      focusNode: widget.focusNode,
      onSelect: widget.onSelect,
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      focusScale: 1.06,
      ensureVisible: false,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _focused ? Colors.white : Colors.transparent,
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x40FFFFFF),
                    blurRadius: 18,
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label,
              style: AppTypography.ui(
                color: textColor,
                fontSize: 14.5,
                fontWeight: _focused
                    ? FontWeight.w800
                    : (widget.active ? FontWeight.w700 : FontWeight.w600),
                letterSpacing: -0.1,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              width: (!_focused && widget.active) ? 22 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(99),
                boxShadow: (!_focused && widget.active)
                    ? const [
                        BoxShadow(
                          color: Color(0x99E50914),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
