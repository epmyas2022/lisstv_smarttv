import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_shimmer.dart';

class PosterCardSkeleton extends StatelessWidget {
  const PosterCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const AspectRatio(
      aspectRatio: 2 / 3,
      child: AppShimmer(width: double.infinity, height: double.infinity),
    );
  }
}
