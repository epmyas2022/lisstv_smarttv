import 'package:lisstv_smarttv/core/network/pocketbase_client.dart';
import 'package:lisstv_smarttv/features/my_list/domain/entities/favorite_item.dart';
import 'package:lisstv_smarttv/features/my_list/domain/repositories/favorites_repository.dart';

class PocketBaseFavoritesRepository implements FavoritesRepository {
  PocketBaseFavoritesRepository(this._client);

  final PocketBaseClient _client;

  @override
  Future<List<FavoriteItem>> fetchAll() async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) return const [];

    final record = await _client.pb
        .collection('users')
        .getOne(userId, fields: 'bookmarks');
    final raw = record.data['bookmarks'];
    if (raw is! List) return const [];

    return raw
        .whereType<Map<String, dynamic>>()
        .map(FavoriteItem.fromJson)
        .toList(growable: false);
  }

  @override
  Future<void> saveAll(List<FavoriteItem> items) async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) return;

    await _client.pb.collection('users').update(
      userId,
      body: {
        'bookmarks': items.map((e) => e.toJson()).toList(growable: false),
      },
    );
  }
}
