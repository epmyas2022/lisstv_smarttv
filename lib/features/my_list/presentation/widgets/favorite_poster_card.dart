import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/media/poster_card.dart';
import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';

class FavoritePosterCard extends StatelessWidget {
  const FavoritePosterCard({
    super.key,
    required this.item,
    required this.onSelect,
    required this.onRemove,
    this.focusNode,
    this.autofocus = false,
  });

  final FavoriteItem item;
  final VoidCallback onSelect;
  final VoidCallback onRemove;
  final FocusNode? focusNode;
  final bool autofocus;

  void _openContextMenu(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.surfaceBorder),
        ),
        child: SizedBox(
          width: 340,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  MediaFormatters.cleanTitle(item.title),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                TvFocusable(
                  autofocus: true,
                  onSelect: () {
                    Navigator.of(context).pop();
                    onSelect();
                  },
                  focusScale: 1.02,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    color: AppColors.surfaceHover,
                    child: const Text(
                      'Ver detalles',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TvFocusable(
                  onSelect: () {
                    Navigator.of(context).pop();
                    onRemove();
                  },
                  focusScale: 1.02,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    color: AppColors.surfaceHover,
                    child: const Text(
                      'Quitar de Mi Lista',
                      style: TextStyle(
                        color: AppColors.brand,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PosterCard(
      focusNode: focusNode,
      autofocus: autofocus,
      title: item.title,
      imageUrl: item.image,
      year: item.year,
      rating: item.rating,
      onSelect: onSelect,
      onSecondaryAction: () => _openContextMenu(context),
    );
  }
}
