import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class NavLinkItem extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      onSelect: onSelect,
      focusScale: 1.04,
      ensureVisible: false,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: active ? const Color(0x14FFFFFF) : Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: active ? AppColors.textPrimary : AppColors.textSecondary,
                fontSize: 16,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: active ? 28 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
