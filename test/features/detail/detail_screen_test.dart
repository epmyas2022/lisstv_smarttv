import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';
import 'package:lisstv_smarttv/features/detail/domain/repositories/detail_repository.dart';
import 'package:lisstv_smarttv/features/detail/presentation/controllers/detail_controller.dart';
import 'package:lisstv_smarttv/features/detail/presentation/screens/detail_screen.dart';
import 'package:lisstv_smarttv/features/my_list/domain/repositories/favorites_repository.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/controllers/favorites_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockDetailRepo extends Mock implements DetailRepository {}

class _MockFavoritesRepo extends Mock implements FavoritesRepository {}

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  testWidgets('DetailScreen renders series seasons and switches active season', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final detailRepo = _MockDetailRepo();
    final favRepo = _MockFavoritesRepo();
    final authRepo = _MockAuthRepo();

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => favRepo.fetchAll()).thenAnswer((_) async => []);
    when(() => detailRepo.getDetail('/serie/dark', provider: 'megadede')).thenAnswer(
      (_) async => const MediaDetail(
        link: '/serie/dark',
        title: 'Dark',
        image: '',
        backgroundImage: '',
        rating: '8.8',
        year: '2017',
        duration: '50m',
        tags: ['Sci-Fi'],
        caption: 'Synopsis text',
        type: 'serie',
        provider: 'megadede',
        seasons: [
          Season(
            season: '1',
            episodes: [
              Episode(
                link: '/serie/dark#s1-e1',
                title: 'Secrets',
                image: '',
                numberEpisode: '1',
                caption: 'Ep 1',
              ),
            ],
          ),
          Season(
            season: '2',
            episodes: [
              Episode(
                link: '/serie/dark#s2-e1',
                title: 'Beginnings',
                image: '',
                numberEpisode: '1',
                caption: 'S2 Ep 1',
              ),
            ],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(authRepo),
          detailRepositoryProvider.overrideWithValue(detailRepo),
          favoritesRepositoryProvider.overrideWithValue(favRepo),
        ],
        child: MaterialApp(
          home: DetailScreen(
            link: '/serie/dark',
            provider: 'megadede',
            onPlay: (_) {},
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dark'), findsOneWidget);
    expect(find.text('Secrets'), findsOneWidget);

    await tester.tap(find.text('Temporada 2'));
    await tester.pumpAndSettle();
    expect(find.text('Beginnings'), findsOneWidget);
  });
}
