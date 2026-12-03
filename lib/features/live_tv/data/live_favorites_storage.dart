import 'package:shared_preferences/shared_preferences.dart';

class LiveFavoritesStorage {
  static const String storageKey = 'lisstv_live_favorites';

  Future<Set<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.get(storageKey);
      if (raw is List<String>) {
        return raw.where((id) => id.trim().isNotEmpty).toSet();
      }
      if (raw is List) {
        return raw
            .whereType<String>()
            .where((id) => id.trim().isNotEmpty)
            .toSet();
      }
      return <String>{};
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> save(Set<String> ids) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(storageKey, ids.toList(growable: false));
    } catch (_) {
      // Ignore local storage errors gracefully.
    }
  }
}
