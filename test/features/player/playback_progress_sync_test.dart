import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_progress_sync.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';
import 'package:mocktail/mocktail.dart';

class _MockContinueRepo extends Mock implements ContinueWatchingRepository {}

class _MockTvBridge extends Mock implements TvLauncherBridge {}

void main() {
  setUpAll(() {
    registerFallbackValue(
      const ContinueWatchingItem(
        title: '',
        image: '',
        link: '',
        currentTime: 0,
        duration: 0,
      ),
    );
    registerFallbackValue(
      WatchNextProgram(
        internalId: '',
        title: '',
        description: '',
        posterArtUri: '',
        isSerie: false,
        kind: WatchNextKind.continueWatching,
        positionMs: 0,
        durationMs: 0,
        intentUri: Uri.parse('lisstv://play?link=x'),
      ),
    );
  });

  test('ignores tick when startTime > 20 and currentTime < 5 (initial seek guard)', () async {
    final repo = _MockContinueRepo();
    final bridge = _MockTvBridge();

    final sync = PlaybackProgressSync(
      item: const ContinueWatchingItem(
        title: 'Dune',
        image: 'https://img/dune.jpg',
        link: '/pelicula/dune',
        startTime: 600,
        currentTime: 600,
        duration: 7200,
      ),
      continueRepo: repo,
      tvBridge: bridge,
    );

    await sync.onProgress(currentTime: 2, duration: 7200);
    verifyNever(() => repo.upsert(any(), removeLink: any(named: 'removeLink')));
    verifyNever(() => bridge.upsertWatchNext(any()));
  });

  test('removes movie from continueWatching and Watch Next when remaining < 180s', () async {
    final repo = _MockContinueRepo();
    final bridge = _MockTvBridge();
    when(() => repo.remove('/pelicula/dune')).thenAnswer((_) async {});
    when(() => bridge.removeWatchNext('/pelicula/dune')).thenAnswer((_) async {});

    final sync = PlaybackProgressSync(
      item: const ContinueWatchingItem(
        title: 'Dune',
        image: 'https://img/dune.jpg',
        link: '/pelicula/dune',
        currentTime: 0,
        duration: 3600,
      ),
      continueRepo: repo,
      tvBridge: bridge,
    );

    await sync.onProgress(currentTime: 3500, duration: 3600);
    verify(() => repo.remove('/pelicula/dune')).called(1);
    verify(() => bridge.removeWatchNext('/pelicula/dune')).called(1);
  });

  test('advances series to next episode with WATCH_NEXT_TYPE_NEXT when remaining < 180s', () async {
    final repo = _MockContinueRepo();
    final bridge = _MockTvBridge();
    when(() => repo.upsert(any(), removeLink: any(named: 'removeLink')))
        .thenAnswer((_) async {});
    when(() => bridge.removeWatchNext('/serie/dark#s1-e1')).thenAnswer((_) async {});
    when(() => bridge.upsertWatchNext(any())).thenAnswer((_) async {});

    const nextEp = ContinueWatchingItem(
      title: 'Dark - 1x02',
      image: 'https://img/e2.jpg',
      link: '/serie/dark#s1-e2',
      currentTime: 0,
      duration: 0,
      provider: 'megadede',
    );
    final sync = PlaybackProgressSync(
      item: const ContinueWatchingItem(
        title: 'Dark - 1x01',
        image: 'https://img/e1.jpg',
        link: '/serie/dark#s1-e1',
        currentTime: 0,
        duration: 3000,
        provider: 'megadede',
        next: nextEp,
      ),
      continueRepo: repo,
      tvBridge: bridge,
    );

    await sync.onProgress(currentTime: 2900, duration: 3000);
    verify(
      () => repo.upsert(
        any(that: isA<ContinueWatchingItem>().having((e) => e.link, 'link', '/serie/dark#s1-e2')),
        removeLink: '/serie/dark#s1-e1',
      ),
    ).called(1);
    verify(() => bridge.removeWatchNext('/serie/dark#s1-e1')).called(1);
    verify(
      () => bridge.upsertWatchNext(
        any(that: isA<WatchNextProgram>().having((p) => p.kind, 'kind', WatchNextKind.nextEpisode)),
      ),
    ).called(1);
  });

  test('replaces broken provider link on first progress sync after switching to alternate provider', () async {
    final repo = _MockContinueRepo();
    final bridge = _MockTvBridge();
    when(() => repo.upsert(any(), removeLink: any(named: 'removeLink')))
        .thenAnswer((_) async {});
    when(() => bridge.removeWatchNext('/serie/old-broken#s1-e3')).thenAnswer((_) async {});
    when(() => bridge.upsertWatchNext(any())).thenAnswer((_) async {});

    final sync = PlaybackProgressSync(
      item: const ContinueWatchingItem(
        title: 'Malcolm - 1x03',
        image: 'https://img/e3.jpg',
        link: '/serie/ph-2004--malcolm#s1-e3',
        startTime: 450,
        currentTime: 450,
        duration: 1320,
        provider: 'poseidonhd',
      ),
      continueRepo: repo,
      tvBridge: bridge,
      replacedLink: '/serie/old-broken#s1-e3',
    );

    await sync.onProgress(currentTime: 460, duration: 1320, force: true);
    verify(
      () => repo.upsert(
        any(
          that: isA<ContinueWatchingItem>()
              .having((e) => e.link, 'link', '/serie/ph-2004--malcolm#s1-e3')
              .having((e) => e.provider, 'provider', 'poseidonhd')
              .having((e) => e.currentTime, 'currentTime', 460),
        ),
        removeLink: '/serie/old-broken#s1-e3',
      ),
    ).called(1);
    verify(() => bridge.removeWatchNext('/serie/old-broken#s1-e3')).called(1);
    verify(() => bridge.upsertWatchNext(any())).called(1);
  });
}
