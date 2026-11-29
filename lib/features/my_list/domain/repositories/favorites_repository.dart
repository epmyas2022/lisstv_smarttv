import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';

abstract class FavoritesRepository {
  Future<List<FavoriteItem>> fetchAll();
  Future<void> saveAll(List<FavoriteItem> items);
}
