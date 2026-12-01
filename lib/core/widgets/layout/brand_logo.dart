import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/app/theme/app_typography.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 38});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Liss TV',
    );
  }
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({
    super.key,
    this.fontSize = 27,
  });

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Liss TV',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            'LISS',
            style: AppTypography.brand(
              fontSize: fontSize,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 2),
          Text(
            'TV',
            style: AppTypography.brand(
              fontSize: fontSize,
              color: AppColors.brand,
              shadows: const [
                Shadow(
                  color: Color(0x99E50914),
                  blurRadius: 16,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
