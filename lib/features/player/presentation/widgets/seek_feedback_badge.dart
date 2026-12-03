import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

class SeekFeedbackBadge extends StatelessWidget {
  const SeekFeedbackBadge({
    super.key,
    required this.deltaSeconds,
  });

  final int deltaSeconds;

  @override
  Widget build(BuildContext context) {
    final isForward = deltaSeconds >= 0;
    final label = '${isForward ? '+' : ''}${deltaSeconds}s';

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: deltaSeconds == 0 ? 0.0 : 1.0,
        duration: const Duration(milliseconds: 140),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xCC111318),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0x33FFFFFF)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 20,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isForward
                    ? Icons.fast_forward_rounded
                    : Icons.fast_rewind_rounded,
                color: AppColors.brand,
                size: 24,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
