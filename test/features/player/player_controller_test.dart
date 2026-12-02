import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';
import 'package:lisstv_smarttv/features/detail/domain/repositories/detail_repository.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';
import 'package:lisstv_smarttv/features/player/domain/repositories/stream_repository.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/player_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockStreamRepo extends Mock implements StreamRepository {}

class _MockContinueRepo extends Mock implements ContinueWatchingRepository {}

class _MockDetailRepo extends Mock implements DetailRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(const PlaybackRequest(link: '/pelicula/x'));
  });

  test('hydrates deep link from PocketBase continueWatching first, then falls back to DetailRepository', () async {
    final streamRepo = _MockStreamRepo();
    final continueRepo = _MockContinueRepo();
    final detailRepo = _MockDetailRepo();

    when(() => continueRepo.fetchAll()).thenAnswer(
      (_) async => const [
        ContinueWatchingItem(
          title: 'Dune',
          image: 'https://img/dune.jpg',
          link: '/pelicula/dune',
          currentTime: 900,
          duration: 7200,
          provider: 'gnula',
          context: {'t': 'token-123'},
        ),
      ],
    );
    when(() => streamRepo.resolveStream(any())).thenAnswer(
      (_) async => const StreamSource(
        url: 'https://cdn.test/master.m3u8',
        fallbackUrl: 'https://cdn.test/fallback.m3u8',
        headers: {'Referer': 'https://gnula.test/'},
      ),
    );

    final resolver = PlaybackSessionResolver(
      streamRepo: streamRepo,
      continueRepo: continueRepo,
      detailRepo: detailRepo,
    );

    final session = await resolver.resolve(
      const PlaybackRequest(link: '/pelicula/dune', startTime: 100),
      needsHydration: true,
    );

    expect(session.request.startTime, 900);
    expect(session.request.provider, 'gnula');
    expect(session.request.context?['t'], 'token-123');
    expect(session.source.url, 'https://cdn.test/master.m3u8');

    // Fallback to DetailRepository when item is absent from continueWatching
    when(() => continueRepo.fetchAll()).thenAnswer((_) async => const []);
    when(() => detailRepo.getDetail('/pelicula/new', provider: 'megadede')).thenAnswer(
      (_) async => const MediaDetail(
        link: '/pelicula/new',
        title: 'New Movie',
        image: 'https://img/new.jpg',
        provider: 'megadede',
        context: {'id': '99'},
      ),
    );

    final fallbackSession = await resolver.resolve(
      const PlaybackRequest(link: '/pelicula/new', provider: 'megadede'),
      needsHydration: true,
    );
    expect(fallbackSession.request.title, 'New Movie');
    expect(fallbackSession.request.context?['id'], '99');

    // Series episode fallback hydration preserves episode context and next chain
    when(() => detailRepo.getDetail('/serie/dark', provider: 'gnula')).thenAnswer(
      (_) async => const MediaDetail(
        link: '/serie/dark',
        title: 'Dark',
        image: 'https://img/dark.jpg',
        provider: 'gnula',
        type: 'serie',
        seasons: [
          Season(
            season: '1',
            episodes: [
              Episode(
                link: '/serie/dark#s1-e1',
                title: '1x01 Secrets',
                image: 'https://img/e1.jpg',
                numberEpisode: '1',
                caption: 'Ep 1',
                context: {'epToken': 'tok-ep1'},
              ),
              Episode(
                link: '/serie/dark#s1-e2',
                title: '1x02 Lies',
                image: 'https://img/e2.jpg',
                numberEpisode: '2',
                caption: 'Ep 2',
                context: {'epToken': 'tok-ep2'},
              ),
            ],
          ),
        ],
      ),
    );

    final serieSession = await resolver.resolve(
      const PlaybackRequest(link: '/serie/dark#s1-e1', provider: 'gnula'),
      needsHydration: true,
    );
    expect(serieSession.request.context?['epToken'], 'tok-ep1');
    expect(serieSession.request.next?.link, '/serie/dark#s1-e2');
  });

  group('shouldUseLocalHlsProxy', () {
    test('returns true when StreamSource.directSegments is true', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=https%3A%2F%2Fcdn.test%2Fmaster.m3u8',
          source: const StreamSource(directSegments: true),
          provider: 'megadede',
        ),
        isTrue,
      );
    });

    test('returns true when URL contains directSegments=true query param', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=abc&directSegments=true&referer=x',
          source: const StreamSource(directSegments: false),
          provider: 'megadede',
        ),
        isTrue,
      );
    });

    test('returns true for gnula provider including MinIO cached path', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?path=visionquest-1x02',
          source: const StreamSource(directSegments: false),
          provider: ' Gnula ',
        ),
        isTrue,
      );
    });

    test('returns true for non-gnula proxied providers when directSegments is false', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=https%3A%2F%2Fcdn.test%2Fmaster.m3u8',
          source: const StreamSource(directSegments: false),
          provider: 'megadede',
        ),
        isTrue,
      );
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?path=movie-1',
          source: null,
          provider: null,
        ),
        isTrue,
      );
    });

    test('returns false for empty or non-HTTP(S) URLs', () {
      expect(
        shouldUseLocalHlsProxy(url: '', provider: 'gnula'),
        isFalse,
      );
      expect(
        shouldUseLocalHlsProxy(url: 'file:///local/video.m3u8', provider: 'gnula'),
        isFalse,
      );
    });

    test('resolvePlaybackProvider ignores empty provider and falls back to context provider', () {
      expect(
        resolvePlaybackProvider(
          primary: '  ',
          fallback: 'gnula',
          primaryContext: const {'provider': 'megadede'},
        ),
        'gnula',
      );
      expect(
        resolvePlaybackProvider(
          primary: '',
          fallback: '  ',
          primaryContext: const {'provider': ' Gnula '},
          fallbackContext: const {'provider': 'megadede'},
        ),
        'Gnula',
      );
      expect(
        resolvePlaybackProvider(
          primary: null,
          fallback: null,
          primaryContext: const {},
          fallbackContext: const {'provider': 'gnula'},
        ),
        'gnula',
      );
      expect(
        resolvePlaybackProvider(primary: ' ', fallback: ''),
        isNull,
      );
    });
  });
}
