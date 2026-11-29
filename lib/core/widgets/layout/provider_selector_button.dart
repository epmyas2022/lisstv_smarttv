import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/layout/provider_selector_dialog.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';

class ProviderSelectorButton extends ConsumerWidget {
  const ProviderSelectorButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providersAsync = ref.watch(providersControllerProvider);
    final state = providersAsync.valueOrNull;
    final label = state?.activeProvider?.name ?? 'Servidor';

    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.04,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          border: Border.all(color: AppColors.surfaceBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.dns_outlined, size: 16, color: AppColors.brand),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
