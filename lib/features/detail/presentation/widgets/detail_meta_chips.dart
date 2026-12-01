import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/widgets/media/rating_badge.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';

class DetailMetaChips extends StatelessWidget {
  const DetailMetaChips({super.key, required this.detail});

  final MediaDetail detail;

  @override
  Widget build(BuildContext context) {
    final rating = MediaFormatters.cleanRating(detail.rating);
    final year = MediaFormatters.cleanYear(detail.year);
    final duration = detail.duration?.trim() ?? '';
    final seasonCount = detail.seasons.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (rating.isNotEmpty) RatingBadge(rating: rating, solidBrand: true),
            if (year.isNotEmpty)
              Text(
                year,
                style: const TextStyle(
                  color: Color(0xE6FFFFFF),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (detail.isSerie && seasonCount > 0)
              Text(
                '$seasonCount ${seasonCount == 1 ? 'temporada' : 'temporadas'}',
                style: const TextStyle(
                  color: Color(0xCCFFFFFF),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              )
            else if (duration.isNotEmpty)
              Text(
                duration,
                style: const TextStyle(
                  color: Color(0xCCFFFFFF),
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0x59FFFFFF), width: 1),
              ),
              child: const Text(
                'HD',
                style: TextStyle(
                  color: Color(0xE6FFFFFF),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
        if (detail.tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (var i = 0; i < detail.tags.take(5).length; i++) ...[
                if (i > 0)
                  const Text(
                    '•',
                    style: TextStyle(
                      color: AppColors.brand,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                Text(
                  detail.tags[i],
                  style: const TextStyle(
                    color: Color(0xB3FFFFFF),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
