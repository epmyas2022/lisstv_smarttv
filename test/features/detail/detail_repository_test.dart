import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/detail/data/detail_api_repository.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  test('DetailApiRepository parses seasons/episodes and builds next-episode chain', () async {
    final api = _MockApiClient();
    when(
      () => api.getJson('/api/v1/detail', query: any(named: 'query')),
    ).thenAnswer(
      (_) async => {
        'link': '/serie/dark',
        'title': 'Dark',
        'image': '/api/image?url=poster',
        'backgroundImage': '/api/image?url=bg',
        'rating': '8.8',
        'year': '2017',
        'duration': '50m',
        'tags': ['Sci-Fi', 'Thriller'],
        'caption': 'A missing child sets four families on a frantic hunt.',
        'type': 'serie',
        'provider': 'megadede',
        'episodes': [
          {
            'season': '1',
            'episodes': [
              {
                'link': '/serie/dark#s1-e1',
                'title': '1x01 Secrets',
                'image': '/api/image?url=e1',
                'numberEpisode': '1',
                'caption': 'First episode',
                'context': {'season': 1, 'episode': 1},
              },
              {
                'link': '/serie/dark#s1-e2',
                'title': '1x02 Lies',
                'image': '/api/image?url=e2',
                'numberEpisode': '2',
                'caption': 'Second episode',
                'context': {'season': 1, 'episode': 2},
              },
            ],
          },
        ],
      },
    );

    final repo = DetailApiRepository(api);
    final detail = await repo.getDetail('/serie/dark', provider: 'megadede');
    expect(detail.title, 'Dark');
    expect(detail.isSerie, isTrue);
    expect(detail.seasons.single.episodes.length, 2);

    final chain = buildNextEpisodeChain(
      seriesTitle: detail.title,
      seasons: detail.seasons,
      current: detail.seasons.single.episodes.first,
      provider: detail.provider,
    );
    expect(chain?.link, '/serie/dark#s1-e2');
    expect(chain?.title, 'Dark - 1x02 Lies');
  });
}
