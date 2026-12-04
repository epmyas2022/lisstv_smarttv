import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:material_ui/material_ui.dart';

class LiveZapToast extends StatelessWidget {
  const LiveZapToast({
    super.key,
    required this.channel,
  });

  final LiveChannel channel;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xCC1C1C20),
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(color: const Color(0x26FFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x99000000),
              blurRadius: 32,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFFF2D38),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0xE6FF2D38),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              channel.formattedNumber,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xB3FFFFFF),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              channel.name,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              channel.group,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0x80FFFFFF),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
