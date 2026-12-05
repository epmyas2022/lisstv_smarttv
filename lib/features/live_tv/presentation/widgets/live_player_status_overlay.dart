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
    this.activeSourceIndex = 0,
    this.retryFocusNode,
  });

  final LiveChannel channel;
  final int activeSourceIndex;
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

    // Sleek compact floating pill matching web LiveVideoPlayer buffering indicator
    if (isLoading) {
      return IgnorePointer(
        child: Align(
          alignment: const Alignment(0, -0.18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xBF1C1C20),
              borderRadius: const BorderRadius.all(Radius.circular(999)),
              border: Border.all(color: const Color(0x26FFFFFF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x99000000),
                  blurRadius: 32,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    channel.effectiveSources.length > 1
                        ? 'Sintonizando ${channel.name} · Señal ${activeSourceIndex + 1}'
                        : 'Sintonizando ${channel.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.2,
                      color: Color(0xE6FFFFFF),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Error card matching web LiveVideoPlayer offline overlay (elevated above shelf)
    return Align(
      alignment: const Alignment(0, -0.28),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        decoration: BoxDecoration(
          color: const Color(0xE61A1B20),
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          border: Border.all(color: const Color(0x26FFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0xBF000000),
              blurRadius: 56,
              offset: Offset(0, 22),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: const BorderRadius.all(Radius.circular(999)),
                border: Border.all(color: const Color(0x1AFFFFFF)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFF2D38),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Canal ${channel.formattedNumber} · ${channel.group}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xBFFFFFFF),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Señal temporalmente no disponible',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              errorMessage ??
                  'No se pudo conectar con la transmisión en vivo de ${channel.name}.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0x99FFFFFF),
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
        ? (_focused ? Colors.white : const Color(0xF2FFFFFF))
        : (_focused ? const Color(0x38FFFFFF) : const Color(0x1FFFFFFF));
    final fg = widget.primary ? AppColors.background : Colors.white;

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
            Icon(widget.icon, size: 15, color: fg),
            const SizedBox(width: 6),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 12.5,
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
