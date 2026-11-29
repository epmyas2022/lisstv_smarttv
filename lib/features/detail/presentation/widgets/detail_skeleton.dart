import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_shimmer.dart';

class DetailSkeleton extends StatelessWidget {
  const DetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppConfig.tvOverscanHorizontal),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppShimmer(width: 185, height: 278),
          const SizedBox(width: 32),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                SizedBox(height: 40),
                AppShimmer(width: 360, height: 42),
                SizedBox(height: 16),
                AppShimmer(width: 240, height: 22),
                SizedBox(height: 18),
                AppShimmer(width: 520, height: 80),
                SizedBox(height: 24),
                AppShimmer(width: 220, height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
