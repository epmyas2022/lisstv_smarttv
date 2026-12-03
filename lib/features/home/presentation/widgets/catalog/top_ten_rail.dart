import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:material_ui/material_ui.dart';

class TopTenRail extends StatelessWidget {
  const TopTenRail({
    super.key,
    required this.items,
    required this.onSelectItem,
    this.onSecondaryActionItem,
    this.firstItemFocusNode,
  });

  final List<MediaItem> items;
  final ValueChanged<MediaItem> onSelectItem;
  final ValueChanged<MediaItem>? onSecondaryActionItem;
  final FocusNode? firstItemFocusNode;

  static List<MediaItem> selectTopRated(
    List<MediaItem> catalogItems, {
    int limit = 10,
    double minRating = 6.5,
  }) {
    final seen = <String>{};
    final scored = <(MediaItem item, double score)>[];
    for (final item in catalogItems) {
      if (!seen.add(item.link)) continue;
      final cleaned = MediaFormatters.cleanRating(item.rating);
      final parsed = double.tryParse(cleaned.replaceAll(',', '.'));
      if (parsed != null && parsed >= minRating) {
        scored.add((item, parsed));
      }
    }
    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(limit).map((e) => e.$1).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    if (items.length < 3) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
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
                  width: 4,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Top ${items.length} mejor calificadas',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppConfig.tvOverscanHorizontal,
              vertical: 14,
            ),
            child: Row(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SizedBox(width: 24),
                  _TopTenCard(
                    rank: i + 1,
                    item: items[i],
                    focusNode: i == 0 ? firstItemFocusNode : null,
                    onSelect: () => onSelectItem(items[i]),
                    onSecondaryAction: onSecondaryActionItem != null
                        ? () => onSecondaryActionItem!(items[i])
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTenCard extends StatelessWidget {
  const _TopTenCard({
    required this.rank,
    required this.item,
    required this.onSelect,
    this.onSecondaryAction,
    this.focusNode,
  });

  final int rank;
  final MediaItem item;
  final VoidCallback onSelect;
  final VoidCallback? onSecondaryAction;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final rankText = '$rank';
    final isTwoDigits = rank >= 10;
    final cardWidth = isTwoDigits ? 256.0 : 218.0;
    final fontSize = isTwoDigits ? 104.0 : 124.0;
    final letterSpacing = isTwoDigits ? -6.0 : -3.0;

    return SizedBox(
      width: cardWidth,
      height: 236,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: -4,
            child: IgnorePointer(
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (bounds) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFFFFFF),
                    Color(0xFFC5CBD6),
                    Color(0xFF4B5263),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ).createShader(bounds),
                child: Text(
                  rankText,
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: fontSize,
                    fontWeight: FontWeight.w900,
                    height: 0.88,
                    letterSpacing: letterSpacing,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 156,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xCC000000),
                    blurRadius: 18,
                    offset: Offset(-8, 4),
                  ),
                ],
              ),
              child: PosterCard(
                focusNode: focusNode,
                title: item.title,
                imageUrl: item.image,
                year: item.year,
                rating: item.rating,
                onSelect: onSelect,
                onSecondaryAction: onSecondaryAction,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
