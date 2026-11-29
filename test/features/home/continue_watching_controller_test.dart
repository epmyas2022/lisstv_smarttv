import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';
import 'package:mocktail/mocktail.dart';

class _MockContinueRepo extends Mock implements ContinueWatchingRepository {}

class _MockTvBridge extends Mock implements TvLauncherBridge {}

class _MockAuthRepo extends Mock implements AuthRepository {}

void main() {
  setUpAll(() {
    registerFallbackValue(<WatchNextProgram>[]);
  });

  test('loads items most-recent-first, syncs Watch Next, removes cleanly, and resets on logout', () async {
    final repo = _MockContinueRepo();
    final bridge = _MockTvBridge();
    final authRepo = _MockAuthRepo();

    const older = ContinueWatchingItem(
      title: 'Older',
      image: 'https://img/1.jpg',
      link: '/pelicula/older',
      currentTime: 60,
      duration: 3600,
      provider: 'megadede',
    );
    const newer = ContinueWatchingItem(
      title: 'Newer',
      image: 'https://img/2.jpg',
      link: '/pelicula/newer',
      currentTime: 300,
      duration: 3600,
      provider: 'gnula',
    );

    when(() => authRepo.restoreSession()).thenAnswer(
      (_) async => const AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac'),
    );
    when(() => authRepo.logout()).thenAnswer((_) async {});
    when(() => repo.fetchAll()).thenAnswer((_) async => [newer, older]);
    when(() => repo.remove('/pelicula/newer')).thenAnswer((_) async {});
    when(() => bridge.syncWatchNextList(any())).thenAnswer((_) async {});
    when(() => bridge.removeWatchNext('/pelicula/newer')).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepo),
        continueWatchingRepositoryProvider.overrideWithValue(repo),
        tvLauncherBridgeProvider.overrideWithValue(bridge),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final items = await container.read(continueWatchingControllerProvider.future);
    expect(items.map((e) => e.title).toList(), ['Newer', 'Older']);
    verify(() => bridge.syncWatchNextList(any())).called(1);

    await container
        .read(continueWatchingControllerProvider.notifier)
        .remove('/pelicula/newer');

    expect(
      container.read(continueWatchingControllerProvider).valueOrNull?.length,
      1,
    );
    verify(() => repo.remove('/pelicula/newer')).called(1);
    verify(() => bridge.removeWatchNext('/pelicula/newer')).called(1);

    await container.read(authControllerProvider.notifier).logout();
    final afterLogout =
        await container.read(continueWatchingControllerProvider.future);
    expect(afterLogout, isEmpty);
  });
}
