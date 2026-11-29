import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/widgets/layout/tv_top_navbar.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCatalogRepo extends Mock implements CatalogRepository {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('hides Películas tab when active provider has supportsMovies == false', (
    tester,
  ) async {
    final repo = _MockCatalogRepo();
    when(() => repo.getProviders()).thenAnswer(
      (_) async => const ProvidersResult(
        activeProvider: 'serieslan',
        providers: [
          ProviderInfo(
            id: 'serieslan',
            name: 'SeriesLan',
            enabled: true,
            supportsMovies: false,
            supportsSeries: true,
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: TvTopNavbar(
              activeDestination: TvNavDestination.home,
              onSelectDestination: (_) {},
              onOpenSearch: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Series'), findsOneWidget);
    expect(find.text('Mi Lista'), findsOneWidget);
    expect(find.text('Películas'), findsNothing);
  });
}
