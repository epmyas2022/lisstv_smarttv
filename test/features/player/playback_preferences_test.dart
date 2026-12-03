import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_preferences_controller.dart';
import 'package:lisstv_smarttv/features/profile/presentation/widgets/playback_preferences_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlaybackPreferencesController', () {
    test('persists autoPlay, seekStepSeconds, and bufferProfile', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final initial = await container.read(playbackPreferencesProvider.future);
      expect(initial.autoPlayNextEpisode, isTrue);
      expect(initial.seekStepSeconds, 10);
      expect(initial.bufferProfile, BufferProfile.balanced);
      expect(initial.startupMaxWait, const Duration(seconds: 7));

      final notifier = container.read(playbackPreferencesProvider.notifier);
      await notifier.setAutoPlayNextEpisode(false);
      await notifier.setSeekStepSeconds(30);
      await notifier.setBufferProfile(BufferProfile.high);

      final updated = container.read(playbackPreferencesProvider).valueOrNull!;
      expect(updated.autoPlayNextEpisode, isFalse);
      expect(updated.seekStepSeconds, 30);
      expect(updated.bufferProfile, BufferProfile.high);
      expect(updated.startupMinSegments, 4);
      expect(updated.startupMaxWait, const Duration(seconds: 12));

      // Verify persistence in a fresh container
      final container2 = ProviderContainer();
      addTearDown(container2.dispose);
      final restored = await container2.read(playbackPreferencesProvider.future);
      expect(restored.autoPlayNextEpisode, isFalse);
      expect(restored.seekStepSeconds, 30);
      expect(restored.bufferProfile, BufferProfile.high);
    });
  });

  group('PlaybackPreferencesSection', () {
    testWidgets('updates preferences when tapping TV option pills', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(24),
                child: PlaybackPreferencesSection(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Preferencias de reproducción'), findsOneWidget);
      await tester.tap(find.text('Desactivado'));
      await tester.tap(find.text('15s'));
      await tester.tap(find.text('Rápido (3s)'));
      await tester.pumpAndSettle();

      final prefs = container.read(playbackPreferencesProvider).valueOrNull!;
      expect(prefs.autoPlayNextEpisode, isFalse);
      expect(prefs.seekStepSeconds, 15);
      expect(prefs.bufferProfile, BufferProfile.fast);
    });
  });
}
