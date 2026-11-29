import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';

class RatingBadge extends StatelessWidget {
  const RatingBadge({
    super.key,
    required this.rating,
    this.solidBrand = false,
  });

  final String rating;
  final bool solidBrand;

  @override
  Widget build(BuildContext context) {
    if (rating.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: solidBrand ? AppColors.brand : Colors.black.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: solidBrand ? Colors.transparent : AppColors.surfaceBorder,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.star_rounded,
            size: 13,
            color: solidBrand ? AppColors.textPrimary : AppColors.ratingAmber,
          ),
          const SizedBox(width: 4),
          Text(
            rating,
            style: TextStyle(
              color: solidBrand ? AppColors.textPrimary : AppColors.ratingAmber,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
