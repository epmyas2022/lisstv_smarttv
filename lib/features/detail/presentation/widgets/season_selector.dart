import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';

class SeasonSelector extends StatelessWidget {
  const SeasonSelector({
    super.key,
    required this.seasons,
    required this.activeSeason,
    required this.onSelectSeason,
  });

  final List<Season> seasons;
  final String activeSeason;
  final ValueChanged<String> onSelectSeason;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Row(
        children: [
          for (final s in seasons) ...[
            _SeasonPill(
              label: 'Temporada ${s.season}',
              active: s.season == activeSeason,
              onSelect: () => onSelectSeason(s.season),
            ),
            const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}

class _SeasonPill extends StatefulWidget {
  const _SeasonPill({
    required this.label,
    required this.active,
    required this.onSelect,
  });

  final String label;
  final bool active;
  final VoidCallback onSelect;

  @override
  State<_SeasonPill> createState() => _SeasonPillState();
}

class _SeasonPillState extends State<_SeasonPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final textColor = _focused
        ? AppColors.background
        : (widget.active ? AppColors.textPrimary : const Color(0x99FFFFFF));

    return TvFocusable(
      onSelect: widget.onSelect,
      onFocusChange: (focused) {
        if (_focused != focused) setState(() => _focused = focused);
      },
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          color: _focused
              ? Colors.white
              : (widget.active
                  ? const Color(0x1EFFFFFF)
                  : const Color(0x0DFFFFFF)),
          border: Border.all(
            color: _focused
                ? Colors.white
                : (widget.active
                    ? const Color(0x38FFFFFF)
                    : const Color(0x18FFFFFF)),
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.label,
              style: TextStyle(
                color: textColor,
                fontSize: 13.5,
                fontWeight: _focused ? FontWeight.w800 : FontWeight.w700,
                letterSpacing: -0.1,
              ),
            ),
            if (widget.active && !_focused) ...[
              const SizedBox(height: 3),
              Container(
                width: 24,
                height: 2.5,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x99E50914),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
