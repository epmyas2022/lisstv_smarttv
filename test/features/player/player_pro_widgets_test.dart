import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/next_episode_banner.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_episodes_drawer.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/seek_feedback_badge.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/tv_progress_slider.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Player Pro widgets', () {
    testWidgets('TvProgressSlider shows endsAtLabel and remaining time', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TvProgressSlider(
              positionSeconds: 120,
              durationSeconds: 600,
              bufferedSeconds: 240,
              endsAtLabel: 'Termina a las 21:45',
              onSeekBack: () {},
              onSeekForward: () {},
            ),
          ),
        ),
      );

      expect(find.text('2:00'), findsOneWidget);
      expect(find.text('Termina a las 21:45'), findsOneWidget);
      expect(find.text('-8:00  /  10:00'), findsOneWidget);
    });

    testWidgets('SeekFeedbackBadge formats forward and rewind deltas', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SeekFeedbackBadge(deltaSeconds: 20)),
        ),
      );
      expect(find.text('+20s'), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: SeekFeedbackBadge(deltaSeconds: -10)),
        ),
      );
      expect(find.text('-10s'), findsOneWidget);
    });

    testWidgets('NextEpisodeBanner displays countdown and triggers cancel', (
      tester,
    ) async {
      var cancelled = false;
      var playedNext = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NextEpisodeBanner(
              nextTitle: 'Episodio 2',
              countdownSeconds: 8,
              onPlayNext: () => playedNext = true,
              onCancelAutoPlay: () => cancelled = true,
            ),
          ),
        ),
      );

      expect(find.text('SIGUIENTE EN 8s'), findsOneWidget);
      expect(find.text('Cancelar reproducción automática'), findsOneWidget);

      await tester.tap(find.text('Cancelar reproducción automática'));
      expect(cancelled, isTrue);

      await tester.tap(find.text('Episodio 2'));
      expect(playedNext, isTrue);
    });

    testWidgets('PlayerEpisodesDrawer switches seasons and selects episode', (
      tester,
    ) async {
      Episode? selected;
      final seasons = [
        const Season(
          season: '1',
          episodes: [
            Episode(
              link: '/serie/dark#s1-e1',
              title: 'Secretos',
              image: '',
              numberEpisode: '1',
              caption: 'T1 E1',
            ),
          ],
        ),
        const Season(
          season: '2',
          episodes: [
            Episode(
              link: '/serie/dark#s2-e1',
              title: 'Principios y finales',
              image: '',
              numberEpisode: '1',
              caption: 'T2 E1',
            ),
          ],
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlayerEpisodesDrawer(
              seriesTitle: 'Dark',
              seasons: seasons,
              currentEpisodeLink: '/serie/dark#s1-e1',
              loading: false,
              onSelectEpisode: (ep) => selected = ep,
              onClose: () {},
            ),
          ),
        ),
      );

      expect(find.text('Secretos'), findsOneWidget);
      await tester.tap(find.text('Temporada 2'));
      await tester.pumpAndSettle();

      expect(find.text('Principios y finales'), findsOneWidget);
      await tester.tap(find.text('Principios y finales'));
      expect(selected?.link, '/serie/dark#s2-e1');
    });
  });
}
