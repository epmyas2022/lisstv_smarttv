import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/continue_watching/panoramic_continue_card.dart';

class ContinueWatchingSection extends StatelessWidget {
  const ContinueWatchingSection({
    super.key,
    required this.items,
    required this.onPlay,
    required this.onRemove,
    this.onOpenDetail,
    this.firstItemFocusNode,
    this.scrollController,
    this.onSectionFocused,
  });

  final List<ContinueWatchingItem> items;
  final ValueChanged<ContinueWatchingItem> onPlay;
  final ValueChanged<ContinueWatchingItem> onRemove;
  final ValueChanged<ContinueWatchingItem>? onOpenDetail;
  final FocusNode? firstItemFocusNode;
  final ScrollController? scrollController;
  final VoidCallback? onSectionFocused;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConfig.tvOverscanHorizontal,
            ),
            child: Row(
              children: [
                Container(
                  width: 5,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Continuar viendo',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${items.length}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 212,
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onFocusChange: (focused) {
                if (focused) onSectionFocused?.call();
              },
              child: FocusTraversalGroup(
                policy: ReadingOrderTraversalPolicy(),
                child: ListView.separated(
                controller: scrollController,
                scrollDirection: Axis.horizontal,
                scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConfig.tvOverscanHorizontal,
                  vertical: 8,
                ),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder: (_, index) {
                  final item = items[index];
                  return PanoramicContinueCard(
                    focusNode: index == 0 ? firstItemFocusNode : null,
                    item: item,
                    onPlay: () => onPlay(item),
                    onRemove: () => onRemove(item),
                    onOpenDetail: onOpenDetail != null
                        ? () => onOpenDetail!(item)
                        : null,
                  );
                },
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }
}
