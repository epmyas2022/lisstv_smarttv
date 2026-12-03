import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_favorites_storage.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_tv_api_repository.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_stream_source.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  group('LiveTvApiRepository', () {
    late _MockApiClient api;
    late LiveTvApiRepository repo;

    setUp(() {
      api = _MockApiClient();
      repo = LiveTvApiRepository(
        api,
        baseUrl: 'https://lisstv.isaacdev.site',
      );
    });

    test(
      'getChannels parses catalog, resolves relative logos, formats channel numbers, and defaults unknown streamHint to auto',
      () async {
        when(
          () => api.getJson(
            '/api/v1/live/channels',
            query: any(named: 'query'),
          ),
        ).thenAnswer(
          (_) async => {
            'total': 2,
            'page': 1,
            'hasMore': false,
            'categories': ['Deportes', 'Noticias'],
            'channels': [
              {
                'id': 'ch-1',
                'number': 5,
                'name': 'ESPN',
                'group': 'Deportes',
                'logo': '/logo-with-background.png',
                'streamHint': 'hls',
                'playbackUrl': '/api/live/stream?channelId=ch-1',
              },
              {
                'id': 'ch-2',
                'number': 12,
                'name': 'CNN',
                'group': 'Noticias',
                'logo': 'https://cdn.example.com/cnn.png',
                'streamHint': 'unknown-hint',
                'playbackUrl': '/api/live/stream?channelId=ch-2',
              },
            ],
          },
        );

        final catalog = await repo.getChannels();

        verify(
          () => api.getJson('/api/v1/live/channels', query: null),
        ).called(1);
        expect(catalog.total, 2);
        expect(catalog.categories, ['Deportes', 'Noticias']);
        expect(catalog.channels, hasLength(2));

        final first = catalog.channels.first;
        expect(first.id, 'ch-1');
        expect(first.number, 5);
        expect(first.formattedNumber, '05');
        expect(first.logo, 'https://lisstv.isaacdev.site/logo-with-background.png');
        expect(first.streamHint, LiveStreamHint.hls);
        expect(
          first.playbackUrl,
          'https://lisstv.isaacdev.site/api/live/stream?channelId=ch-1',
        );

        final second = catalog.channels.last;
        expect(second.formattedNumber, '12');
        expect(second.logo, 'https://cdn.example.com/cnn.png');
        expect(second.streamHint, LiveStreamHint.auto);
      },
    );

    test(
      'resolveStream requests mode=native, parses mpegts/hls format, and resolves relative stream URLs',
      () async {
        when(
          () => api.postJson(
            '/api/v1/live/stream',
            body: {'channelId': 'ch-1', 'mode': 'native'},
          ),
        ).thenAnswer(
          (_) async => {
            'channelId': 'ch-1',
            'number': 5,
            'name': 'ESPN',
            'group': 'Deportes',
            'logo': '/logo-with-background.png',
            'format': 'mpegts',
            'mimeType': 'video/mp2t',
            'url': '/api/live/stream?t=abc&kind=entry&raw=1',
            'relativeUrl': '/api/live/stream?t=abc&kind=entry&raw=1',
            'expiresAt': '2026-12-04T06:00:00.000Z',
          },
        );

        final source = await repo.resolveStream('ch-1');

        verify(
          () => api.postJson(
            '/api/v1/live/stream',
            body: {'channelId': 'ch-1', 'mode': 'native'},
          ),
        ).called(1);
        expect(source.channelId, 'ch-1');
        expect(source.format, LiveStreamFormat.mpegts);
        expect(source.mimeType, 'video/mp2t');
        expect(
          source.url,
          'https://lisstv.isaacdev.site/api/live/stream?t=abc&kind=entry&raw=1',
        );
        expect(source.expiresAt, DateTime.utc(2026, 12, 4, 6));
      },
    );
  });

  group('LiveFavoritesStorage', () {
    test('loads empty set initially and persists/reloads favorite IDs', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = LiveFavoritesStorage();

      expect(await storage.load(), isEmpty);

      await storage.save({'ch-1', 'ch-3'});
      expect(await storage.load(), {'ch-1', 'ch-3'});
    });

    test('returns empty set when stored value is malformed', () async {
      SharedPreferences.setMockInitialValues({
        LiveFavoritesStorage.storageKey: 'not-a-list',
      });
      final storage = LiveFavoritesStorage();

      expect(await storage.load(), isEmpty);
    });
  });
}
