import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late _MockAuthRepository repo;

  setUp(() {
    repo = _MockAuthRepository();
  });

  test('restoreSession emits AuthUser when repository returns a valid user', () async {
    const user = AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac');
    when(() => repo.restoreSession()).thenAnswer((_) async => user);

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    final result = await container.read(authControllerProvider.future);
    expect(result, user);
  });

  test('login updates state on success and surfaces AuthFailure on failure', () async {
    const user = AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac');
    when(() => repo.restoreSession()).thenAnswer((_) async => null);
    when(() => repo.login('a@b.com', 'secret')).thenAnswer((_) async => user);
    when(() => repo.login('a@b.com', 'wrong'))
        .thenThrow(const AuthFailure('Correo o contraseña incorrectos'));

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final notifier = container.read(authControllerProvider.notifier);

    await expectLater(
      () => notifier.login('a@b.com', 'wrong'),
      throwsA(isA<AuthFailure>()),
    );

    await notifier.login('a@b.com', 'secret');
    expect(container.read(authControllerProvider).valueOrNull, user);
  });

  test('logout clears state to null', () async {
    const user = AuthUser(id: 'u1', email: 'a@b.com', name: 'Isaac');
    when(() => repo.restoreSession()).thenAnswer((_) async => user);
    when(() => repo.logout()).thenAnswer((_) async {});

    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).logout();

    expect(container.read(authControllerProvider).valueOrNull, isNull);
    verify(() => repo.logout()).called(1);
  });
}
