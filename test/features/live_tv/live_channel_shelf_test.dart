import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/controllers/live_tv_controller.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_channel_card.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_channel_shelf.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_player_status_overlay.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_zap_toast.dart';
import 'package:material_ui/material_ui.dart';

LiveChannel _ch(int number, String name, String group, {String logo = ''}) =>
    LiveChannel(
      id: 'ch-$number',
      number: number,
      name: name,
      group: group,
      logo: logo,
      streamHint: LiveStreamHint.hls,
      playbackUrl: 'https://lisstv.isaacdev.site/api/live/stream?channelId=ch-$number',
    );

void main() {
  testWidgets(
    'LiveChannelShelf renders active channel header, action cluster without fullscreen, category pills, and channel cards',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final ch1 = _ch(1, 'ESPN', 'Deportes');
      final ch2 = _ch(2, 'CNN', 'Noticias');
      String? selectedCategory;
      LiveChannel? selectedChannel;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                LiveChannelShelf(
                  visible: true,
                  activeChannel: ch1,
                  filteredChannels: [ch1, ch2],
                  categories: const ['Deportes', 'Noticias'],
                  selectedCategory: kLiveCategoryAll,
                  favoritesCount: 1,
                  isActiveFavorite: true,
                  muted: false,
                  isFavorite: (id) => id == 'ch-1',
                  onSelectCategory: (cat) => selectedCategory = cat,
                  onSelectChannel: (ch) => selectedChannel = ch,
                  onToggleFavorite: (_) {},
                  onPrevChannel: () {},
                  onNextChannel: () {},
                  onToggleMute: () {},
                  onOpenGuide: () {},
                  onOpenSearch: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('EN VIVO'), findsOneWidget);
      expect(find.text('Canal 01'), findsOneWidget);
      expect(find.text('ESPN'), findsAtLeastNWidgets(1));
      expect(find.text('Anterior'), findsOneWidget);
      expect(find.text('Siguiente'), findsOneWidget);
      expect(find.text('Buscar canal'), findsOneWidget);
      expect(find.text('Guía completa'), findsOneWidget);
      expect(find.text('Pantalla completa'), findsNothing);

      expect(find.text('Todos'), findsOneWidget);
      expect(find.text('Favoritos (1)'), findsOneWidget);
      expect(find.text('Deportes'), findsAtLeastNWidgets(1));
      expect(find.text('Noticias'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Favoritos (1)'));
      await tester.pump();
      expect(selectedCategory, kLiveCategoryFavorites);

      await tester.tap(find.text('CNN'));
      await tester.pump();
      expect(selectedChannel?.id, 'ch-2');
    },
  );

  testWidgets(
    'LiveChannelCard renders formatted number, active subtitle, and falls back to local logo asset when logo is empty',
    (tester) async {
      final ch = _ch(4, 'Discovery', 'Documentales', logo: '');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: LiveChannelCard(
                channel: ch,
                isActive: true,
                isFavorite: true,
                compact: true,
                onSelect: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('04'), findsOneWidget);
      expect(find.text('Discovery'), findsOneWidget);
      expect(find.text('Viendo ahora · Documentales'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    },
  );

  testWidgets(
    'LivePlayerStatusOverlay shows error message and invokes Reintentar and Siguiente canal',
    (tester) async {
      var retried = false;
      var nextTapped = false;
      final ch = _ch(7, 'HBO', 'Cine');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LivePlayerStatusOverlay(
              channel: ch,
              isLoading: false,
              errorMessage: 'Señal no disponible',
              onRetry: () => retried = true,
              onNextChannel: () => nextTapped = true,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Señal no disponible'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(retried, isTrue);

      await tester.tap(find.text('Siguiente canal'));
      await tester.pump();
      expect(nextTapped, isTrue);
    },
  );

  testWidgets('LiveZapToast displays channel number, name, and group', (tester) async {
    final ch = _ch(9, 'History', 'Cultura');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LiveZapToast(channel: ch),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('09'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Cultura'), findsOneWidget);
  });
}
