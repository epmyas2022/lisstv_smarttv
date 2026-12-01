import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';

class HeroMetadataRow extends StatelessWidget {
  const HeroMetadataRow({
    super.key,
    required this.isSerie,
    this.year,
    this.duration,
    this.tags = const [],
  });

  final bool isSerie;
  final String? year;
  final String? duration;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    final parts = <Widget>[];
    void addDot() {
      if (parts.isNotEmpty) {
        parts.add(
          const Text('•', style: TextStyle(color: AppColors.textMuted)),
        );
      }
    }

    if (year != null && year!.isNotEmpty) {
      parts.add(
        Text(
          year!,
          style: const TextStyle(
            color: Color(0xE6FFFFFF),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }
    if (duration != null && duration!.isNotEmpty) {
      addDot();
      parts.add(
        Text(
          duration!,
          style: const TextStyle(
            color: Color(0xCCFFFFFF),
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    addDot();
    parts.add(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x4DFFFFFF)),
        ),
        child: Text(
          isSerie ? 'SERIE' : 'PELÍCULA',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );

    if (tags.isNotEmpty) {
      addDot();
      parts.add(
        Text(
          tags.take(3).join('  •  '),
          style: const TextStyle(
            color: Color(0xCCFFFFFF),
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: parts,
    );
  }
}
