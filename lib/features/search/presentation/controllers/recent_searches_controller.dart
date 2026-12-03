import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final recentSearchesProvider =
    AsyncNotifierProvider<RecentSearchesController, List<String>>(
  RecentSearchesController.new,
);

class RecentSearchesController extends AsyncNotifier<List<String>> {
  static const _prefsKey = 'lisstv_recent_searches';
  static const _maxItems = 8;

  @override
  Future<List<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_prefsKey) ?? const [];
  }

  Future<void> add(String rawQuery) async {
    final clean = rawQuery.trim();
    if (clean.length < 2) return;
    final current = state.valueOrNull ?? const <String>[];
    final lower = clean.toLowerCase();
    final updated = <String>[
      clean,
      ...current.where((item) => item.toLowerCase() != lower),
    ].take(_maxItems).toList(growable: false);

    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, updated);
  }

  Future<void> remove(String query) async {
    final current = state.valueOrNull ?? const <String>[];
    final lower = query.toLowerCase();
    final updated = current
        .where((item) => item.toLowerCase() != lower)
        .toList(growable: false);

    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, updated);
  }

  Future<void> clearAll() async {
    state = const AsyncData(<String>[]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }
}
