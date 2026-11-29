import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/home/data/catalog_api_repository.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  test('CatalogApiRepository maps providers and catalog items with resolved URLs', () async {
    final api = _MockApiClient();
    when(() => api.getJson('/api/v1/providers')).thenAnswer(
      (_) async => {
        'activeProvider': 'megadede',
        'providers': [
          {
            'id': 'megadede',
            'name': 'Megadede',
            'enabled': true,
            'disabledReason': null,
            'supportsMovies': true,
            'supportsSeries': true,
          },
          {
            'id': 'serieslan',
            'name': 'SeriesLan',
            'enabled': true,
            'disabledReason': null,
            'supportsMovies': false,
            'supportsSeries': true,
          },
        ],
      },
    );
    when(
      () => api.getJson('/api/v1/catalog', query: any(named: 'query')),
    ).thenAnswer(
      (_) async => {
        'provider': 'megadede',
        'lastPageNumber': 5,
        'hasMore': true,
        'items': [
          {
            'id': '1',
            'link': '/pelicula/dune',
            'image': '/api/image?url=https%3A%2F%2Fimg.test%2Fdune.jpg',
            'rating': '★ 8.5',
            'title': 'Dune',
            'year': '2024',
            'type': 'movie',
            'provider': 'megadede',
            'context': {'token': 'abc'},
          },
        ],
      },
    );

    final repo = CatalogApiRepository(api);
    final providers = await repo.getProviders();
    expect(providers.activeProvider, 'megadede');
    expect(providers.providers.length, 2);
    expect(providers.providers[1].supportsMovies, isFalse);

    final catalog = await repo.getCatalog(provider: 'megadede', page: 1);
    expect(catalog.hasMore, isTrue);
    expect(catalog.items.single.title, 'Dune');
    expect(
      catalog.items.single.image,
      'https://lisstv.isaacdev.site/api/image?url=https%3A%2F%2Fimg.test%2Fdune.jpg',
    );
  });
}
