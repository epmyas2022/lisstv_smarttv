import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/catalog/poster_quick_actions_dialog.dart';
import 'package:lisstv_smarttv/features/home/presentation/widgets/catalog/top_ten_rail.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Home Pro widgets', () {
    test('TopTenRail.selectTopRated sorts descending and filters low/empty ratings', () {
      final items = [
        const MediaItem(link: '/a', image: '', title: 'A', rating: '★ 7.2'),
        const MediaItem(link: '/b', image: '', title: 'B', rating: '9.1'),
        const MediaItem(link: '/c', image: '', title: 'C', rating: '5.0'),
        const MediaItem(link: '/d', image: '', title: 'D', rating: ''),
        const MediaItem(link: '/e', image: '', title: 'E', rating: '8.4'),
        const MediaItem(link: '/b', image: '', title: 'B dup', rating: '9.1'),
      ];

      final top = TopTenRail.selectTopRated(items);
      expect(top.map((e) => e.title).toList(), ['B', 'E', 'A']);
    });

    testWidgets('PosterQuickActionsDialog triggers favorite toggle and detail', (
      tester,
    ) async {
      var toggled = false;
      var openedDetail = false;
      var played = false;

      const movie = MediaItem(
        link: '/pelicula/dune',
        image: '',
        title: 'Dune: Part Two',
        year: '2024',
        rating: '8.7',
        type: 'movie',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => PosterQuickActionsDialog(
                    item: movie,
                    isFavorite: false,
                    onPlay: () => played = true,
                    onOpenDetail: () => openedDetail = true,
                    onToggleFavorite: () => toggled = true,
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Reproducir ahora'), findsOneWidget);
      expect(find.text('Ver detalles'), findsOneWidget);
      expect(find.text('Agregar a Mi Lista'), findsOneWidget);

      await tester.tap(find.text('Agregar a Mi Lista'));
      await tester.pumpAndSettle();
      expect(toggled, isTrue);
      expect(openedDetail, isFalse);
      expect(played, isFalse);
    });
  });
}
