import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card_skeleton.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';

class CatalogPosterGrid extends StatelessWidget {
  const CatalogPosterGrid({
    super.key,
    required this.items,
    required this.onSelectItem,
    this.onSecondaryActionItem,
    this.isLoadingMore = false,
    this.onNearEnd,
    this.firstItemFocusNode,
  });

  final List<MediaItem> items;
  final ValueChanged<MediaItem> onSelectItem;
  final ValueChanged<MediaItem>? onSecondaryActionItem;
  final bool isLoadingMore;
  final VoidCallback? onNearEnd;
  final FocusNode? firstItemFocusNode;

  @override
  Widget build(BuildContext context) {
    final totalCount = items.length + (isLoadingMore ? 6 : 0);

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(
        AppConfig.tvOverscanHorizontal,
        20,
        AppConfig.tvOverscanHorizontal,
        48,
      ),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 6,
          mainAxisSpacing: 20,
          crossAxisSpacing: 18,
          childAspectRatio: 2 / 3,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index >= items.length) {
              return const PosterCardSkeleton();
            }
            if (index >= items.length - 6 && onNearEnd != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                onNearEnd?.call();
              });
            }
            final item = items[index];
            return PosterCard(
              focusNode: index == 0 ? firstItemFocusNode : null,
              title: item.title,
              imageUrl: item.image,
              year: item.year,
              rating: item.rating,
              onSelect: () => onSelectItem(item),
              onSecondaryAction: onSecondaryActionItem != null
                  ? () => onSecondaryActionItem!(item)
                  : null,
            );
          },
          childCount: totalCount,
        ),
      ),
    );
  }
}
