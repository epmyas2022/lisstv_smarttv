import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';

abstract class ContinueWatchingRepository {
  Future<List<ContinueWatchingItem>> fetchAll();
  Future<void> upsert(ContinueWatchingItem item, {String? removeLink});
  Future<void> remove(String link);
}
