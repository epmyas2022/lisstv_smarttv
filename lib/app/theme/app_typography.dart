import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class AppTypography {
  const AppTypography._();

  static const String primaryFontFamily = 'Poppins';
  static const String brandFontFamily = 'Poppins';

  static TextStyle brand({
    required double fontSize,
    required Color color,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: brandFontFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: -0.8,
      height: 1.0,
      shadows: shadows,
    );
  }

  static TextStyle ui({
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    double letterSpacing = 0.0,
    double? height,
  }) {
    return TextStyle(
      fontFamily: primaryFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextTheme darkTextTheme() {
    final base = ThemeData.dark().textTheme.apply(
          fontFamily: primaryFontFamily,
          bodyColor: AppColors.textSecondary,
          displayColor: AppColors.textPrimary,
        );

    return base.copyWith(
      displayLarge: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 48,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.06,
        letterSpacing: -1.2,
      ),
      displayMedium: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 36,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.1,
        letterSpacing: -0.8,
      ),
      headlineMedium: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w800,
        color: AppColors.textPrimary,
        height: 1.2,
        letterSpacing: -0.4,
      ),
      titleLarge: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.25,
        letterSpacing: -0.3,
      ),
      titleMedium: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        height: 1.3,
        letterSpacing: -0.1,
      ),
      bodyLarge: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
        height: 1.55,
      ),
      bodyMedium: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.textSecondary,
        height: 1.45,
      ),
      bodySmall: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted,
        height: 1.35,
      ),
      labelLarge: const TextStyle(
        fontFamily: primaryFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
        letterSpacing: 0.1,
      ),
    );
  }
}
