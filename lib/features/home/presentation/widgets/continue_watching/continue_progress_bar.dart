import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';

class ContinueProgressBar extends StatelessWidget {
  const ContinueProgressBar({super.key, required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return Container(
      height: 4,
      width: double.infinity,
      color: const Color(0x26FFFFFF),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: clamped,
        child: Container(color: AppColors.brand),
      ),
    );
  }
}
