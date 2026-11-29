import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/catalog_page.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';
import 'package:lisstv_smarttv/features/search/presentation/controllers/search_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockCatalogRepo extends Mock implements CatalogRepository {}

void main() {
  test('SearchController queries catalog with search term', () async {
    final repo = _MockCatalogRepo();
    when(
      () => repo.getCatalog(
        provider: any(named: 'provider'),
        search: 'batman',
        page: 1,
      ),
    ).thenAnswer(
      (_) async => const CatalogPage(
        provider: 'megadede',
        lastPageNumber: 1,
        hasMore: false,
        items: [
          MediaItem(link: '/pelicula/batman', image: '', title: 'Batman'),
        ],
      ),
    );

    final container = ProviderContainer(
      overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    await container.read(searchControllerProvider.notifier).search('batman');
    final state = container.read(searchControllerProvider);
    expect(state.items.single.title, 'Batman');
  });
}
