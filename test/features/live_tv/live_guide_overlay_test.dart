import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_guide_overlay.dart';
import 'package:material_ui/material_ui.dart';

LiveChannel _ch(int number, String name, String group) => LiveChannel(
      id: 'ch-$number',
      number: number,
      name: name,
      group: group,
      logo: '',
      streamHint: LiveStreamHint.hls,
      playbackUrl: 'https://lisstv.isaacdev.site/api/live/stream?channelId=ch-$number',
    );

void main() {
  final ch1 = _ch(1, 'ESPN', 'Deportes');
  final ch2 = _ch(2, 'CNN', 'Noticias');
  final ch3 = _ch(3, 'HBO', 'Cine');
  final allChannels = [ch1, ch2, ch3];
  final grouped = {
    'Cine': [ch3],
    'Deportes': [ch1],
    'Noticias': [ch2],
  };

  testWidgets(
    'renders Favoritos + grouped category shelves and total count when searchQuery is empty',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiveGuideOverlay(
              channels: allChannels,
              groupedChannels: grouped,
              favoriteChannels: [ch2],
              searchResults: const [],
              activeChannelId: 'ch-1',
              searchQuery: '',
              focusSearchOnOpen: false,
              isFavorite: (id) => id == 'ch-2',
              onSearchChanged: (_) {},
              onSelectChannel: (_) {},
              onToggleFavorite: (_) {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 canales en vivo'), findsOneWidget);
      expect(find.text('Favoritos'), findsOneWidget);
      expect(find.text('Deportes'), findsAtLeastNWidgets(1));
      expect(find.text('Noticias'), findsAtLeastNWidgets(1));
      expect(find.text('Cine'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'renders search results grid and empty search state when searchQuery is non-empty',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiveGuideOverlay(
              channels: allChannels,
              groupedChannels: grouped,
              favoriteChannels: const [],
              searchResults: [ch1],
              activeChannelId: 'ch-1',
              searchQuery: 'esp',
              focusSearchOnOpen: false,
              isFavorite: (_) => false,
              onSearchChanged: (_) {},
              onSelectChannel: (_) {},
              onToggleFavorite: (_) {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 resultados'), findsOneWidget);
      expect(find.text('ESPN'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LiveGuideOverlay(
              channels: allChannels,
              groupedChannels: grouped,
              favoriteChannels: const [],
              searchResults: const [],
              activeChannelId: 'ch-1',
              searchQuery: 'zzzz',
              focusSearchOnOpen: false,
              isFavorite: (_) => false,
              onSearchChanged: (_) {},
              onSelectChannel: (_) {},
              onToggleFavorite: (_) {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Sin canales que coincidan'), findsOneWidget);
    },
  );

  testWidgets(
    'D-Pad Select enters native search editing and Escape/ArrowDown exits cleanly without focus errors',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String latestQuery = '';
      var closeCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                final results = latestQuery.isEmpty
                    ? const <LiveChannel>[]
                    : allChannels
                        .where(
                          (c) => c.name
                              .toLowerCase()
                              .contains(latestQuery.toLowerCase()),
                        )
                        .toList();
                return LiveGuideOverlay(
                  channels: allChannels,
                  groupedChannels: grouped,
                  favoriteChannels: const [],
                  searchResults: results,
                  activeChannelId: 'ch-1',
                  searchQuery: latestQuery,
                  focusSearchOnOpen: true,
                  isFavorite: (_) => false,
                  onSearchChanged: (val) => setState(() => latestQuery = val),
                  onSelectChannel: (_) {},
                  onToggleFavorite: (_) {},
                  onClose: () => closeCount++,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Press Select on the focused search pill to enter edit mode
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'CNN');
      await tester.pumpAndSettle();
      expect(latestQuery, 'CNN');

      // Press Escape while editing -> exits edit mode cleanly without closing guide
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closeCount, 0);

      // Press Escape again when not editing -> closes guide
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closeCount, 1);
    },
  );

  testWidgets('selecting a channel invokes onSelectChannel and onClose', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    LiveChannel? picked;
    var closed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveGuideOverlay(
            channels: allChannels,
            groupedChannels: grouped,
            favoriteChannels: const [],
            searchResults: const [],
            activeChannelId: 'ch-1',
            searchQuery: '',
            focusSearchOnOpen: false,
            isFavorite: (_) => false,
            onSearchChanged: (_) {},
            onSelectChannel: (ch) => picked = ch,
            onToggleFavorite: (_) {},
            onClose: () => closed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('HBO'));
    await tester.pump();

    expect(picked?.id, 'ch-3');
    expect(closed, isTrue);
  });

  testWidgets(
    'ArrowDown with empty search results keeps focus on search box and Limpiar restores focus to search box',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String query = 'zzzz';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return LiveGuideOverlay(
                  channels: allChannels,
                  groupedChannels: grouped,
                  favoriteChannels: const [],
                  searchResults: const [],
                  activeChannelId: 'ch-1',
                  searchQuery: query,
                  focusSearchOnOpen: true,
                  isFavorite: (_) => false,
                  onSearchChanged: (val) => setState(() => query = val),
                  onSelectChannel: (_) {},
                  onToggleFavorite: (_) {},
                  onClose: () {},
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Press ArrowDown on search box when searchResults is empty -> must stay focused on search box
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_guide_search_box');

      // Move right to Limpiar button and press Select -> clears query and restores focus to search box
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_guide_clear_btn');
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      expect(query, isEmpty);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_guide_search_box');

      // Move right from empty search box -> focuses Cerrar button directly
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_guide_close_btn');
    },
  );
}
