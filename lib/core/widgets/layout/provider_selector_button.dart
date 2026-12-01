import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/app/theme/app_typography.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/layout/provider_selector_dialog.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';

class ProviderSelectorButton extends ConsumerStatefulWidget {
  const ProviderSelectorButton({super.key});

  @override
  ConsumerState<ProviderSelectorButton> createState() =>
      _ProviderSelectorButtonState();
}

class _ProviderSelectorButtonState
    extends ConsumerState<ProviderSelectorButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final providersAsync = ref.watch(providersControllerProvider);
    final state = providersAsync.valueOrNull;
    final label = state?.activeProvider?.name ?? 'Servidor';

    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onSelect: state == null
          ? null
          : () => showDialog<void>(
                context: context,
                builder: (_) => ProviderSelectorDialog(
                  providers: state.providers,
                  activeProviderId: state.activeProviderId,
                  onSelected: (id) => ref
                      .read(providersControllerProvider.notifier)
                      .selectProvider(id),
                ),
              ),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: _focused ? Colors.white : const Color(0x18FFFFFF),
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          border: Border.all(
            color: _focused ? Colors.white : const Color(0x24FFFFFF),
          ),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x40FFFFFF),
                    blurRadius: 18,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.dns_outlined, size: 16, color: AppColors.brand),
            const SizedBox(width: 8),
            Text(
              label,
              style: AppTypography.ui(
                color: _focused ? AppColors.background : AppColors.textPrimary,
                fontSize: 14,
                fontWeight: _focused ? FontWeight.w700 : FontWeight.w600,
                letterSpacing: -0.1,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: _focused ? AppColors.background : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
