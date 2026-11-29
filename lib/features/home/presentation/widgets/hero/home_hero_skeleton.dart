import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_shimmer.dart';

class HomeHeroSkeleton extends StatelessWidget {
  const HomeHeroSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConfig.tvOverscanHorizontal,
        110,
        AppConfig.tvOverscanHorizontal,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          AppShimmer(width: 110, height: 24),
          SizedBox(height: 16),
          AppShimmer(width: 460, height: 48),
          SizedBox(height: 14),
          AppShimmer(width: 300, height: 20),
          SizedBox(height: 14),
          AppShimmer(width: 560, height: 60),
          SizedBox(height: 22),
          Row(
            children: [
              AppShimmer(width: 170, height: 48),
              SizedBox(width: 14),
              AppShimmer(width: 190, height: 48),
            ],
          ),
        ],
      ),
    );
  }
}
