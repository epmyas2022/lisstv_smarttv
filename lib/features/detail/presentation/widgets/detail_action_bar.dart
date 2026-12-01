import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class DetailActionBar extends StatelessWidget {
  const DetailActionBar({
    super.key,
    required this.isFavorite,
    required this.onPlay,
    required this.onToggleFavorite,
    required this.onBack,
    this.onActionFocused,
    this.playLabel = 'Reproducir',
  });

  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onToggleFavorite;
  final VoidCallback onBack;
  final VoidCallback? onActionFocused;
  final String playLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _NetflixPrimaryButton(
          autofocus: true,
          label: playLabel,
          icon: Icons.play_arrow_rounded,
          onSelect: onPlay,
          onFocused: onActionFocused,
        ),
        const SizedBox(width: 14),
        _NetflixSecondaryButton(
          label: isFavorite ? 'En Mi Lista' : 'Mi Lista',
          icon: isFavorite ? Icons.check_rounded : Icons.add_rounded,
          highlighted: isFavorite,
          onSelect: onToggleFavorite,
          onFocused: onActionFocused,
        ),
        const SizedBox(width: 12),
        _NetflixIconAction(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Volver',
          onSelect: onBack,
          onFocused: onActionFocused,
        ),
      ],
    );
  }
}

class _NetflixPrimaryButton extends StatefulWidget {
  const _NetflixPrimaryButton({
    required this.label,
    required this.icon,
    required this.onSelect,
    this.autofocus = false,
    this.onFocused,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelect;
  final bool autofocus;
  final VoidCallback? onFocused;

  @override
  State<_NetflixPrimaryButton> createState() => _NetflixPrimaryButtonState();
}

class _NetflixPrimaryButtonState extends State<_NetflixPrimaryButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      autofocus: widget.autofocus,
      ensureVisible: false,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          color: _focused ? Colors.white : const Color(0xFFEBEBEB),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x59FFFFFF),
                    blurRadius: 24,
                    spreadRadius: 0,
                  ),
                ]
              : const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              color: AppColors.background,
              size: 26,
            ),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: const TextStyle(
                color: AppColors.background,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetflixSecondaryButton extends StatefulWidget {
  const _NetflixSecondaryButton({
    required this.label,
    required this.icon,
    required this.onSelect,
    this.highlighted = false,
    this.onFocused,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelect;
  final bool highlighted;
  final VoidCallback? onFocused;

  @override
  State<_NetflixSecondaryButton> createState() =>
      _NetflixSecondaryButtonState();
}

class _NetflixSecondaryButtonState extends State<_NetflixSecondaryButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final fgColor = _focused ? AppColors.background : AppColors.textPrimary;

    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(10)),
          color: _focused
              ? Colors.white
              : (widget.highlighted
                  ? const Color(0x2EFFFFFF)
                  : const Color(0x1EFFFFFF)),
          border: Border.all(
            color: _focused
                ? Colors.white
                : (widget.highlighted
                    ? const Color(0x66FFFFFF)
                    : const Color(0x2EFFFFFF)),
            width: 1.2,
          ),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x40FFFFFF),
                    blurRadius: 20,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              color: (!_focused && widget.highlighted)
                  ? AppColors.brand
                  : fgColor,
              size: 21,
            ),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: TextStyle(
                color: fgColor,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NetflixIconAction extends StatefulWidget {
  const _NetflixIconAction({
    required this.icon,
    required this.tooltip,
    required this.onSelect,
    this.onFocused,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onSelect;
  final VoidCallback? onFocused;

  @override
  State<_NetflixIconAction> createState() => _NetflixIconActionState();
}

class _NetflixIconActionState extends State<_NetflixIconAction> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.08,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
        if (focused) widget.onFocused?.call();
      },
      onSelect: widget.onSelect,
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _focused ? Colors.white : const Color(0x1EFFFFFF),
            border: Border.all(
              color: _focused ? Colors.white : const Color(0x2EFFFFFF),
              width: 1.2,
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
          child: Icon(
            widget.icon,
            color: _focused ? AppColors.background : AppColors.textPrimary,
            size: 22,
          ),
        ),
      ),
    );
  }
}
