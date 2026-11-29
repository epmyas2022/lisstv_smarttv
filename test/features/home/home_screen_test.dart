import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/catalog_page.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/screens/home_screen.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/noop_tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockCatalogRepo extends Mock implements CatalogRepository {}

class _MockContinueRepo extends Mock implements ContinueWatchingRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('HomeScreen handles hasMore: true pagination without build-time setState error', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final catalogRepo = _MockCatalogRepo();
    final continueRepo = _MockContinueRepo();
    final authRepo = _MockAuthRepo();

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => catalogRepo.getProviders()).thenAnswer(
      (_) async => const ProvidersResult(
        activeProvider: 'megadede',
        providers: [
          ProviderInfo(
            id: 'megadede',
            name: 'Megadede',
            enabled: true,
            supportsMovies: true,
            supportsSeries: true,
          ),
        ],
      ),
    );
    when(
      () => catalogRepo.getCatalog(
        provider: any(named: 'provider'),
        filter: any(named: 'filter'),
        search: any(named: 'search'),
        page: 1,
      ),
    ).thenAnswer(
      (_) async => const CatalogPage(
        provider: 'megadede',
        lastPageNumber: 2,
        hasMore: true,
        items: [
          MediaItem(
            link: '/pelicula/dune',
            image: '',
            title: 'Dune: Part Two',
            year: '2024',
            rating: '8.7',
            type: 'movie',
            provider: 'megadede',
          ),
        ],
      ),
    );
    when(
      () => catalogRepo.getCatalog(
        provider: any(named: 'provider'),
        filter: any(named: 'filter'),
        search: any(named: 'search'),
        page: 2,
      ),
    ).thenAnswer(
      (_) async => const CatalogPage(
        provider: 'megadede',
        lastPageNumber: 2,
        hasMore: false,
        items: [
          MediaItem(
            link: '/pelicula/arrival',
            image: '',
            title: 'Arrival',
            year: '2016',
            rating: '8.0',
            type: 'movie',
            provider: 'megadede',
          ),
        ],
      ),
    );
    when(() => continueRepo.fetchAll()).thenAnswer(
      (_) async => const [
        ContinueWatchingItem(
          title: 'Interstellar',
          image: '',
          link: '/pelicula/interstellar',
          currentTime: 600,
          duration: 3600,
          provider: 'megadede',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          catalogRepositoryProvider.overrideWithValue(catalogRepo),
          continueWatchingRepositoryProvider.overrideWithValue(continueRepo),
          tvLauncherBridgeProvider.overrideWithValue(const NoOpTvLauncherBridge()),
        ],
        child: MaterialApp(
          home: HomeScreen(
            onNavigateFilter: (_) {},
            onOpenMyList: () {},
            onOpenSearch: () {},
            onOpenProfile: () {},
            onOpenDetail: (_, _) {},
            onPlayItem: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dune: Part Two'), findsWidgets);
    expect(find.text('Arrival'), findsOneWidget);
    expect(find.text('Continuar viendo'), findsOneWidget);
    expect(find.text('Interstellar'), findsOneWidget);
    expect(find.text('Explorar catálogo'), findsOneWidget);

    // Verify arrowDown from Reproducir moves focus to Continue Watching first card
    final playFocus = FocusManager.instance.primaryFocus;
    expect(playFocus?.debugLabel, 'hero_play');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'continue_first');

    // Move back up to Reproducir, then right to Más información, then arrowDown
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'continue_first');
  });

  testWidgets('HomeScreen arrowDown works at MiTV 1280x720 directional mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.33125;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final catalogRepo = _MockCatalogRepo();
    final continueRepo = _MockContinueRepo();
    final authRepo = _MockAuthRepo();

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => catalogRepo.getProviders()).thenAnswer(
      (_) async => const ProvidersResult(
        activeProvider: 'megadede',
        providers: [
          ProviderInfo(
            id: 'megadede',
            name: 'Megadede',
            enabled: true,
            supportsMovies: true,
            supportsSeries: true,
          ),
        ],
      ),
    );
    when(
      () => catalogRepo.getCatalog(
        provider: any(named: 'provider'),
        filter: any(named: 'filter'),
        search: any(named: 'search'),
        page: any(named: 'page'),
      ),
    ).thenAnswer(
      (_) async => const CatalogPage(
        provider: 'megadede',
        lastPageNumber: 1,
        hasMore: false,
        items: [
          MediaItem(
            link: '/pelicula/dune',
            image: '',
            title: 'Dune: Part Two',
            year: '2024',
            rating: '8.7',
            type: 'movie',
            provider: 'megadede',
          ),
        ],
      ),
    );
    when(() => continueRepo.fetchAll()).thenAnswer(
      (_) async => const [
        ContinueWatchingItem(
          title: 'Interstellar',
          image: '',
          link: '/pelicula/interstellar',
          currentTime: 600,
          duration: 3600,
          provider: 'megadede',
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          catalogRepositoryProvider.overrideWithValue(catalogRepo),
          continueWatchingRepositoryProvider.overrideWithValue(continueRepo),
          tvLauncherBridgeProvider.overrideWithValue(const NoOpTvLauncherBridge()),
        ],
        child: MaterialApp(
          builder: (context, child) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(navigationMode: NavigationMode.directional),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: HomeScreen(
            onNavigateFilter: (_) {},
            onOpenMyList: () {},
            onOpenSearch: () {},
            onOpenProfile: () {},
            onOpenDetail: (_, _) {},
            onPlayItem: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(FocusManager.instance.primaryFocus?.debugLabel, 'hero_play');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'continue_first');
  });

  testWidgets('HomeScreen redirects unsupported filter without fetching invalid catalog query', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final catalogRepo = _MockCatalogRepo();
    final continueRepo = _MockContinueRepo();
    final authRepo = _MockAuthRepo();
    String? navigatedFilter = 'untouched';

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => catalogRepo.getProviders()).thenAnswer(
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
    when(() => continueRepo.fetchAll()).thenAnswer((_) async => const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          catalogRepositoryProvider.overrideWithValue(catalogRepo),
          continueWatchingRepositoryProvider.overrideWithValue(continueRepo),
          tvLauncherBridgeProvider.overrideWithValue(const NoOpTvLauncherBridge()),
        ],
        child: MaterialApp(
          home: HomeScreen(
            filter: 'peliculas',
            onNavigateFilter: (f) => navigatedFilter = f,
            onOpenMyList: () {},
            onOpenSearch: () {},
            onOpenProfile: () {},
            onOpenDetail: (_, _) {},
            onPlayItem: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(navigatedFilter, isNull);
    verifyNever(
      () => catalogRepo.getCatalog(
        provider: any(named: 'provider'),
        filter: 'peliculas',
        search: any(named: 'search'),
        page: any(named: 'page'),
      ),
    );
  });
}
