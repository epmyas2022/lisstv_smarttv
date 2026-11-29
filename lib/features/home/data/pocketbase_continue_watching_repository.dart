import 'package:lisstv_smarttv/core/network/pocketbase_client.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';

class PocketBaseContinueWatchingRepository
    implements ContinueWatchingRepository {
  PocketBaseContinueWatchingRepository(this._client);

  final PocketBaseClient _client;

  @override
  Future<List<ContinueWatchingItem>> fetchAll() async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) return const [];

    final record = await _client.pb
        .collection('users')
        .getOne(userId, fields: 'continueWatching');
    final raw = record.data['continueWatching'];
    if (raw is! List) return const [];

    // PocketBase stores oldest-first; UI shows most-recent-first.
    return raw
        .whereType<Map<String, dynamic>>()
        .map(ContinueWatchingItem.fromJson)
        .toList()
        .reversed
        .toList(growable: false);
  }

  @override
  Future<void> upsert(ContinueWatchingItem item, {String? removeLink}) async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) return;

    final currentNewestFirst = await fetchAll();
    final chronological = currentNewestFirst.reversed.toList();
    final targetLink = item.normalizedLink;
    final extraRemove =
        removeLink != null ? MediaFormatters.normalizeLink(removeLink) : null;

    chronological.removeWhere(
      (entry) =>
          entry.normalizedLink == targetLink ||
          (extraRemove != null && entry.normalizedLink == extraRemove),
    );
    chronological.add(item);

    await _client.pb.collection('users').update(
      userId,
      body: {
        'continueWatching': chronological.map((e) => e.toJson()).toList(),
      },
    );
  }

  @override
  Future<void> remove(String link) async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) return;

    final target = MediaFormatters.normalizeLink(link);
    final currentNewestFirst = await fetchAll();
    final chronological = currentNewestFirst.reversed
        .where((entry) => entry.normalizedLink != target)
        .toList(growable: false);

    await _client.pb.collection('users').update(
      userId,
      body: {
        'continueWatching': chronological.map((e) => e.toJson()).toList(),
      },
    );
  }
}
