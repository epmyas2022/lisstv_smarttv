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
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.8;

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.surfaceBorder),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: maxDialogHeight,
        ),
        child: SizedBox(
          width: 420,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    'Seleccionar proveedor',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < providers.length; i++) ...[
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: i == providers.length - 1 ? 0 : 10,
                            ),
                            child: _ProviderOptionTile(
                              provider: providers[i],
                              isActive: providers[i].id == activeProviderId,
                              onSelected: onSelected,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProviderOptionTile extends StatelessWidget {
  const _ProviderOptionTile({
    required this.provider,
    required this.isActive,
    required this.onSelected,
  });

  final ProviderInfo provider;
  final bool isActive;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: isActive,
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
        color: isActive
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: provider.enabled
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (!provider.enabled) ...[
              const SizedBox(width: 8),
              Flexible(
                flex: 0,
                child: Text(
                  provider.disabledReason ?? 'Deshabilitado',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ),
            ] else if (isActive) ...[
              const SizedBox(width: 8),
              const Icon(
                Icons.check_circle_rounded,
                color: AppColors.brand,
                size: 20,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
