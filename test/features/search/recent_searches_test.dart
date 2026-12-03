import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/search/presentation/controllers/recent_searches_controller.dart';
import 'package:lisstv_smarttv/features/search/presentation/widgets/search_discovery_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('RecentSearchesController', () {
    test('persists deduplicated searches most-recent-first and supports remove/clear', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(await container.read(recentSearchesProvider.future), isEmpty);

      final notifier = container.read(recentSearchesProvider.notifier);
      await notifier.add('Dune');
      await notifier.add('Dark');
      await notifier.add('dune');
      expect(container.read(recentSearchesProvider).valueOrNull, ['dune', 'Dark']);

      await notifier.remove('Dark');
      expect(container.read(recentSearchesProvider).valueOrNull, ['dune']);

      await notifier.clearAll();
      expect(container.read(recentSearchesProvider).valueOrNull, isEmpty);
    });
  });

  group('SearchDiscoveryPanel', () {
    testWidgets('shows recent and quick suggestions and triggers callbacks', (
      tester,
    ) async {
      String? selected;
      var cleared = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchDiscoveryPanel(
              recentSearches: const ['Interstellar', 'Batman'],
              onSelectQuery: (q) => selected = q,
              onRemoveRecent: (_) {},
              onClearAllRecent: () => cleared = true,
            ),
          ),
        ),
      );

      expect(find.text('Búsquedas recientes'), findsOneWidget);
      expect(find.text('Interstellar'), findsOneWidget);
      expect(find.text('Explorar por tema'), findsOneWidget);
      expect(find.text('Acción'), findsOneWidget);

      await tester.tap(find.text('Interstellar'));
      expect(selected, 'Interstellar');

      await tester.tap(find.text('Limpiar'));
      expect(cleared, isTrue);
    });
  });
}
