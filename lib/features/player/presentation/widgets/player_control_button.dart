import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class PlayerControlButton extends StatelessWidget {
  const PlayerControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onSelect,
    this.large = false,
    this.autofocus = false,
    this.focusNode,
  });

  final IconData icon;
  final String label;
  final VoidCallback onSelect;
  final bool large;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final size = large ? 54.0 : 44.0;
    return TvFocusable(
      focusNode: focusNode,
      autofocus: autofocus,
      onSelect: onSelect,
      ensureVisible: false,
      focusScale: 1.1,
      focusBorderColor: AppColors.textPrimary,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      child: Tooltip(
        message: label,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: large ? AppColors.brand : const Color(0x33FFFFFF),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: AppColors.textPrimary,
            size: large ? 28 : 22,
          ),
        ),
      ),
    );
  }
}
