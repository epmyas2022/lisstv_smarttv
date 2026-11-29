import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';

class SearchResultsGrid extends StatelessWidget {
  const SearchResultsGrid({
    super.key,
    required this.items,
    required this.onSelectItem,
    this.firstItemFocusNode,
  });

  final List<MediaItem> items;
  final ValueChanged<MediaItem> onSelectItem;
  final FocusNode? firstItemFocusNode;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 48),
      scrollCacheExtent: const ScrollCacheExtent.pixels(800),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 18,
        crossAxisSpacing: 16,
        childAspectRatio: 2 / 3,
      ),
      itemCount: items.length,
      itemBuilder: (_, index) {
        final item = items[index];
        return PosterCard(
          focusNode: index == 0 ? firstItemFocusNode : null,
          title: item.title,
          imageUrl: item.image,
          year: item.year,
          rating: item.rating,
          onSelect: () => onSelectItem(item),
        );
      },
    );
  }
}
