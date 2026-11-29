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
      child: Row(
        children: [
          for (final s in seasons) ...[
            TvFocusable(
              onSelect: () => onSelectSeason(s.season),
              focusScale: 1.04,
              borderRadius: const BorderRadius.all(Radius.circular(99)),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: s.season == activeSeason
                      ? AppColors.brand
                      : const Color(0x14FFFFFF),
                  border: Border.all(
                    color: s.season == activeSeason
                        ? AppColors.brand
                        : const Color(0x20FFFFFF),
                  ),
                ),
                child: Text(
                  'Temporada ${s.season}',
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
        ],
      ),
    );
  }
}
