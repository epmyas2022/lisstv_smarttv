import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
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

  testWidgets('renders LISS TV wordmark with red TV and premium white pill focus on nav links', (
    tester,
  ) async {
    final repo = _MockCatalogRepo();
    when(() => repo.getProviders()).thenAnswer(
      (_) async => const ProvidersResult(
        activeProvider: 'megadede',
        providers: [
          ProviderInfo(
            id: 'megadede',
            name: 'MegaDede',
            enabled: true,
            supportsMovies: true,
            supportsSeries: true,
          ),
        ],
      ),
    );

    final inicioFocus = FocusNode(debugLabel: 'inicio');
    addTearDown(inicioFocus.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: TvTopNavbar(
              activeDestination: TvNavDestination.home,
              primaryFocusNode: inicioFocus,
              onSelectDestination: (_) {},
              onOpenSearch: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Wordmark LISS (white) + TV (brand red), no logo Image widget
    expect(find.byType(Image), findsNothing);
    final lissText = tester.widget<Text>(find.text('LISS'));
    final tvText = tester.widget<Text>(find.text('TV'));
    expect(lissText.style?.color, AppColors.textPrimary);
    expect(tvText.style?.color, AppColors.brand);

    // Focus Inicio -> premium white pill with dark ink text
    inicioFocus.requestFocus();
    await tester.pumpAndSettle();

    final inicioText = tester.widget<Text>(find.text('Inicio'));
    expect(inicioText.style?.color, AppColors.background);
  });

  testWidgets('renders En Vivo tab and invokes onSelectDestination with TvNavDestination.liveTv', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repo = _MockCatalogRepo();
    when(() => repo.getProviders()).thenAnswer(
      (_) async => const ProvidersResult(
        activeProvider: 'megadede',
        providers: [
          ProviderInfo(
            id: 'megadede',
            name: 'MegaDede',
            enabled: true,
            supportsMovies: true,
            supportsSeries: true,
          ),
        ],
      ),
    );

    TvNavDestination? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(
            body: TvTopNavbar(
              activeDestination: TvNavDestination.liveTv,
              onSelectDestination: (dest) => selected = dest,
              onOpenSearch: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('En Vivo'), findsOneWidget);
    expect(find.text('MegaDede'), findsNothing);
    await tester.tap(find.text('En Vivo'));
    await tester.pump();
    expect(selected, TvNavDestination.liveTv);
  });
}
