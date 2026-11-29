import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';

class ProviderSelectorDialog extends StatelessWidget {
  const ProviderSelectorDialog({
    super.key,
    required this.providers,
    required this.activeProviderId,
    required this.onSelected,
  });

  final List<ProviderInfo> providers;
  final String activeProviderId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.surfaceBorder),
      ),
      child: SizedBox(
        width: 420,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Seleccionar proveedor',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              for (final provider in providers) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TvFocusable(
                    autofocus: provider.id == activeProviderId,
                    onSelect: provider.enabled
                        ? () {
                            Navigator.of(context).pop();
                            onSelected(provider.id);
                          }
                        : null,
                    focusScale: 1.02,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      color: provider.id == activeProviderId
                          ? AppColors.brand.withValues(alpha: 0.2)
                          : AppColors.surfaceHover,
                      child: Row(
                        children: [
                          Icon(
                            Icons.dns_rounded,
                            size: 18,
                            color: provider.enabled
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              provider.name,
                              style: TextStyle(
                                color: provider.enabled
                                    ? AppColors.textPrimary
                                    : AppColors.textMuted,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!provider.enabled)
                            Text(
                              provider.disabledReason ?? 'Deshabilitado',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            )
                          else if (provider.id == activeProviderId)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.brand,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
