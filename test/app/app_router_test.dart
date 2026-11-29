import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/app/router/app_router.dart';
import 'package:lisstv_smarttv/app/router/app_routes.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  test('PendingDeepLinkController stores and consumes lisstv://play deep link', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final uri = Uri.parse(
      'lisstv://play?link=%2Fpelicula%2Fdune&provider=megadede&startTime=120',
    );
    container.read(pendingDeepLinkProvider.notifier).setPending(uri);
    expect(container.read(pendingDeepLinkProvider), uri);

    final consumed = container.read(pendingDeepLinkProvider.notifier).consume();
    expect(consumed, uri);
    expect(container.read(pendingDeepLinkProvider), isNull);
  });

  testWidgets('appRouterProvider keeps single GoRouter instance across auth changes and consumes pending deep link after login', (
    tester,
  ) async {
    final repo = _MockAuthRepository();
    const user = AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac');
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    when(() => repo.login('a@b.com', 'pass')).thenAnswer((_) async => user);

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    final routerBefore = container.read(appRouterProvider);
    await container.read(authControllerProvider.future);

    final deepLink = Uri.parse(
      'lisstv://play?link=%2Fpelicula%2Fdune&provider=megadede&startTime=120',
    );
    container.read(pendingDeepLinkProvider.notifier).setPending(deepLink);

    await container.read(authControllerProvider.notifier).login('a@b.com', 'pass');
    final routerAfterLogin = container.read(appRouterProvider);

    // Must be the exact same GoRouter instance (not recreated on auth change)
    expect(identical(routerBefore, routerAfterLogin), isTrue);

    // Updating user avatar must also keep the exact same GoRouter instance
    container
        .read(authControllerProvider.notifier)
        .updateUser(user.copyWith(avatarUrl: 'https://img/a.jpg'));
    expect(identical(routerBefore, container.read(appRouterProvider)), isTrue);

    // Verify router redirects to /player when mounted with pending deep link
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: routerBefore),
      ),
    );
    await tester.pump();
    expect(
      routerBefore.routerDelegate.currentConfiguration.uri.path,
      AppRoutes.player,
    );
  });
}
