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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (rating.isNotEmpty) RatingBadge(rating: rating, solidBrand: true),
            if (year.isNotEmpty)
              Text(
                year,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            if (duration.isNotEmpty) ...[
              const Text('•', style: TextStyle(color: AppColors.textMuted)),
              Text(
                duration,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
            const Text('•', style: TextStyle(color: AppColors.textMuted)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0x38FFFFFF)),
              ),
              child: Text(
                detail.isSerie ? 'SERIE DE TV' : 'PELÍCULA',
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0x18FFFFFF),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'HD',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (detail.tags.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tag in detail.tags.take(5))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0x20FFFFFF)),
                  ),
                  child: Text(
                    tag,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
