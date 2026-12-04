import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:material_ui/material_ui.dart';

class LivePlayerStatusOverlay extends StatelessWidget {
  const LivePlayerStatusOverlay({
    super.key,
    required this.channel,
    required this.isLoading,
    required this.errorMessage,
    required this.onRetry,
    required this.onNextChannel,
    this.retryFocusNode,
  });

  final LiveChannel channel;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRetry;
  final VoidCallback onNextChannel;
  final FocusNode? retryFocusNode;

  @override
  Widget build(BuildContext context) {
    if (!isLoading && errorMessage == null) {
      return const SizedBox.shrink();
    }

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        decoration: BoxDecoration(
          color: const Color(0xD913151A),
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          border: Border.all(color: const Color(0x1FFFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0xB3000000),
              blurRadius: 48,
              offset: Offset(0, 18),
            ),
          ],
        ),
        child: isLoading
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 34,
                    height: 34,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: AppColors.brand,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Sintonizando ${channel.name}...',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Canal ${channel.formattedNumber} · ${channel.group}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0x99FFFFFF),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 36,
                    color: AppColors.brand,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    channel.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    errorMessage ?? 'No se pudo cargar la señal en vivo.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xB3FFFFFF),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      _StatusButton(
                        focusNode: retryFocusNode,
                        label: 'Reintentar',
                        icon: Icons.refresh_rounded,
                        primary: true,
                        onSelect: onRetry,
                      ),
                      _StatusButton(
                        label: 'Siguiente canal',
                        icon: Icons.skip_next_rounded,
                        primary: false,
                        onSelect: onNextChannel,
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _StatusButton extends StatefulWidget {
  const _StatusButton({
    required this.label,
    required this.icon,
    required this.primary,
    required this.onSelect,
    this.focusNode,
  });

  final String label;
  final IconData icon;
  final bool primary;
  final VoidCallback onSelect;
  final FocusNode? focusNode;

  @override
  State<_StatusButton> createState() => _StatusButtonState();
}

class _StatusButtonState extends State<_StatusButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.primary
        ? (_focused ? Colors.white : AppColors.brand)
        : (_focused ? Colors.white : const Color(0x24FFFFFF));
    final fg = _focused ? AppColors.background : Colors.white;

    return TvFocusable(
      focusNode: widget.focusNode,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (f) {
        if (_focused != f) setState(() => _focused = f);
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          border: Border.all(
            color: _focused ? Colors.white : const Color(0x26FFFFFF),
            width: _focused ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
