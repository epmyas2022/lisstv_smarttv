import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/features/auth/domain/repositories/auth_repository.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/auth/presentation/screens/login_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  testWidgets(
    'LoginScreen opens inline TV keyboard, types email & password, and displays error on failed login',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final repo = _MockAuthRepository();
      when(() => repo.restoreSession()).thenAnswer((_) async => null);
      when(() => repo.login('q', 'q')).thenThrow(
        const AuthFailure('Correo o contraseña incorrectos'),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(navigationMode: NavigationMode.directional),
              child: LoginScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Iniciar sesión'), findsWidgets);

      // Press Select on email field -> opens inline TV keyboard focused on 'q'
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Siguiente'), findsOneWidget);

      // Press Select on 'q' -> types 'q' into email
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('q'), findsNWidgets(2)); // key + email preview

      // Tap 'Siguiente' -> switches to password
      await tester.tap(find.text('Siguiente'));
      await tester.pumpAndSettle();

      // Press Select on 'q' -> types 'q' into password
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();

      // Submit login via the submit button in LoginCard
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Correo o contraseña incorrectos'), findsOneWidget);
    },
  );
}
