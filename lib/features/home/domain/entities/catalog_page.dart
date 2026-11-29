import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';

class CatalogPage {
  const CatalogPage({
    required this.provider,
    required this.lastPageNumber,
    required this.hasMore,
    required this.items,
  });

  final String provider;
  final int lastPageNumber;
  final bool hasMore;
  final List<MediaItem> items;
}
