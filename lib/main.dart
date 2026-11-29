import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/app.dart';
import 'package:lisstv_smarttv/features/detail/presentation/controllers/detail_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/screens/home_screen.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/hero/home_hero.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 120;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 60 << 20;
  runApp(
    ProviderScope(
      overrides: [
        heroEnrichmentLoaderProvider.overrideWith((ref) {
          return (item) async {
            final detail = await ref
                .read(detailRepositoryProvider)
                .getDetail(item.link, provider: item.provider);
            return HomeHeroData(
              link: detail.link,
              title: detail.title.isNotEmpty ? detail.title : item.title,
              image: detail.image.isNotEmpty ? detail.image : item.image,
              backgroundImage: detail.backgroundImage,
              isSerie: detail.isSerie,
              rating: detail.rating ?? item.rating,
              year: detail.year ?? item.year,
              duration: detail.duration,
              caption: detail.caption,
              tags: detail.tags,
              provider: detail.provider ?? item.provider,
              context: detail.context ?? item.context,
            );
          };
        }),
      ],
      child: const LissTvApp(),
    ),
  );
}
