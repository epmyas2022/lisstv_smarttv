import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';
import 'package:lisstv_smarttv/features/live_tv/data/live_favorites_storage.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_stream_source.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/repositories/live_tv_repository.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/controllers/live_tv_controller.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/screens/live_tv_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

class _MockLiveTvRepository extends Mock implements LiveTvRepository {}

class _MockCatalogRepo extends Mock implements CatalogRepository {}

class _FakeVideoPlayerController extends ValueNotifier<VideoPlayerValue>
    implements VideoPlayerController {
  _FakeVideoPlayerController({
    this.shouldFailInitialize = false,
  }) : super(const VideoPlayerValue(duration: Duration.zero));

  final bool shouldFailInitialize;
  bool disposed = false;
  bool played = false;
  bool paused = false;
  double volume = 1.0;

  @override
  Future<void> initialize() async {
    if (shouldFailInitialize) {
      throw Exception('ExoPlayer init failed');
    }
    value = value.copyWith(
      isInitialized: true,
      isPlaying: true,
      size: const Size(1920, 1080),
    );
  }

  @override
  Future<void> play() async {
    played = true;
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    paused = true;
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> setVolume(double v) async {
    volume = v;
    value = value.copyWith(volume: v);
  }

  @override
  Future<void> dispose() async {
    disposed = true;
    super.dispose();
  }

  @override
  int get playerId => 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

LiveChannel _ch(int number, String name, String group) => LiveChannel(
      id: 'ch-$number',
      number: number,
      name: name,
      group: group,
      logo: '',
      streamHint: LiveStreamHint.hls,
      playbackUrl: 'https://lisstv.isaacdev.site/api/live/stream?channelId=ch-$number',
    );

LiveStreamSource _src(LiveChannel ch, LiveStreamFormat format) =>
    LiveStreamSource(
      channelId: ch.id,
      number: ch.number,
      name: ch.name,
      group: ch.group,
      logo: ch.logo,
      format: format,
      mimeType: format == LiveStreamFormat.mpegts
          ? 'video/mp2t'
          : 'application/vnd.apple.mpegurl',
      url: 'https://lisstv.isaacdev.site/api/live/stream?t=${ch.id}&kind=entry&raw=1',
      relativeUrl: '/api/live/stream?t=${ch.id}&kind=entry&raw=1',
    );

void main() {
  late _MockLiveTvRepository repo;
  late _MockCatalogRepo catalogRepo;
  final ch1 = _ch(1, 'ESPN', 'Deportes');
  final ch2 = _ch(2, 'CNN', 'Noticias');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _MockLiveTvRepository();
    catalogRepo = _MockCatalogRepo();
    when(() => catalogRepo.getProviders()).thenAnswer(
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
    when(() => repo.getChannels()).thenAnswer(
      (_) async => LiveCatalog(
        total: 2,
        categories: const ['Deportes', 'Noticias'],
        channels: [ch1, ch2],
      ),
    );
  });

  Widget buildApp({
    required LiveVideoControllerFactory factory,
    VoidCallback? onBack,
    Duration zapDebounceDuration = Duration.zero,
  }) {
    return ProviderScope(
      overrides: [
        liveTvRepositoryProvider.overrideWithValue(repo),
        liveFavoritesStorageProvider.overrideWithValue(LiveFavoritesStorage()),
        catalogRepositoryProvider.overrideWithValue(catalogRepo),
      ],
      child: MaterialApp(
        home: LiveTvScreen(
          onNavigateFilter: (_) {},
          onOpenMyList: () {},
          onOpenSearch: () {},
          onOpenProfile: () async {},
          onBack: onBack ?? () {},
          controllerFactory: factory,
          videoBuilder: (_, _) => const SizedBox.expand(),
          zapDebounceDuration: zapDebounceDuration,
        ),
      ),
    );
  }

  testWidgets(
    'tunes first channel on mount with VideoFormat.other for mpegts and VideoFormat.hls for hls',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final formatHints = <VideoFormat?>[];
      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.mpegts));
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) {
            formatHints.add(formatHint);
            return _FakeVideoPlayerController();
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(formatHints, [VideoFormat.other]);
      expect(find.text('Canal 01'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();

      expect(formatHints, [VideoFormat.other, VideoFormat.hls]);
      expect(find.text('Canal 02'), findsOneWidget);
    },
  );

  testWidgets(
    'rapid channel switch discards stale stream resolution and disposes stale controller',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final firstCompleter = Completer<LiveStreamSource>();
      final createdControllers = <_FakeVideoPlayerController>[];

      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) => firstCompleter.future);
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) {
            final ctrl = _FakeVideoPlayerController();
            createdControllers.add(ctrl);
            return ctrl;
          },
        ),
      );
      await tester.pump();
      await tester.pump();

      // Zap to ch-2 before ch-1 resolves
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();

      expect(createdControllers, hasLength(1));
      expect(createdControllers.first.disposed, isFalse);

      // Now stale ch-1 completes -> must be ignored without creating/replacing active controller
      firstCompleter.complete(_src(ch1, LiveStreamFormat.hls));
      await tester.pumpAndSettle();

      expect(createdControllers, hasLength(1));
      expect(find.text('Canal 02'), findsOneWidget);
    },
  );

  testWidgets(
    'performs one silent retry on playback init failure before showing LivePlayerStatusOverlay',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) =>
              _FakeVideoPlayerController(shouldFailInitialize: true),
        ),
      );
      await tester.pumpAndSettle();

      verify(() => repo.resolveStream('ch-1')).called(2);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Siguiente canal'), findsOneWidget);
    },
  );

  testWidgets(
    'Escape hides HUD when playing, then calls onBack when HUD is already hidden',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var backCalled = false;
      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
          onBack: () => backCalled = true,
        ),
      );
      await tester.pumpAndSettle();

      // First Escape hides HUD
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(backCalled, isFalse);

      // Second Escape exits LiveTvScreen
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(backCalled, isTrue);
    },
  );

  testWidgets(
    'PopScope intercepts Android TV system back to hide HUD then call onBack, and ExcludeFocus blocks hidden HUD',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var backCalled = false;
      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
          onBack: () => backCalled = true,
        ),
      );
      await tester.pumpAndSettle();

      // PopScope must wrap LiveTvScreen with canPop: false
      final popScope = tester.widget<PopScope<dynamic>>(
        find.byWidgetPredicate((w) => w is PopScope),
      );
      expect(popScope.canPop, isFalse);

      // First system back hides HUD instead of exiting
      popScope.onPopInvokedWithResult?.call(false, null);
      await tester.pumpAndSettle();
      expect(backCalled, isFalse);

      // Hidden navbar & shelf must have ExcludeFocus(excluding: true)
      final excludedNodes = tester
          .widgetList<ExcludeFocus>(find.byType(ExcludeFocus))
          .where((w) => w.excluding)
          .length;
      expect(excludedNodes, greaterThanOrEqualTo(2));

      // Second system back calls onBack
      popScope.onPopInvokedWithResult?.call(false, null);
      await tester.pumpAndSettle();
      expect(backCalled, isTrue);
    },
  );

  testWidgets(
    'runtime playback error after silent retry focuses Reintentar button',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      var callCount = 0;
      late _FakeVideoPlayerController firstController;
      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) {
            callCount++;
            if (callCount == 1) {
              firstController = _FakeVideoPlayerController();
              return firstController;
            }
            return _FakeVideoPlayerController(shouldFailInitialize: true);
          },
        ),
      );
      await tester.pumpAndSettle();

      // Trigger runtime error -> silent retry fails -> Reintentar receives focus
      firstController.value = firstController.value.copyWith(
        errorDescription: 'Network dropped',
      );
      await tester.pumpAndSettle();

      expect(find.text('Reintentar'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_retry');
    },
  );

  testWidgets(
    'debounces rapid zapping and reuses cached stream URL when returning to a channel',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.resolveStream('ch-1')).thenAnswer(
        (_) async => LiveStreamSource(
          channelId: 'ch-1',
          number: 1,
          name: 'ESPN',
          group: 'Deportes',
          logo: '',
          format: LiveStreamFormat.hls,
          mimeType: 'application/vnd.apple.mpegurl',
          url: 'https://lisstv.isaacdev.site/api/live/stream?t=ch-1&kind=entry&raw=1',
          relativeUrl: '/api/live/stream?t=ch-1&kind=entry&raw=1',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 6)),
        ),
      );
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
          zapDebounceDuration: const Duration(milliseconds: 280),
        ),
      );
      await tester.pumpAndSettle();

      // Rapid double zap: ch-1 -> ch-2 -> ch-1 within debounce window
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();

      // ch-2 was skipped by debounce; ch-1 was served from cache without a 2nd network call
      verifyNever(() => repo.resolveStream('ch-2'));
      verify(() => repo.resolveStream('ch-1')).called(1);
    },
  );

  testWidgets(
    'focuses shelf primary control on load and recovers focus if stranded on root node',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
        ),
      );
      await tester.pumpAndSettle();

      // Shelf primary control receives focus automatically on load (never stuck on root)
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_shelf_primary');

      // Pressing Select on Anterior zaps while keeping focus on a real shelf control
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Canal 02'), findsOneWidget);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_shelf_primary');
    },
  );

  testWidgets(
    'revealing hidden HUD with ArrowRight after blind zap focuses shelf controls for interaction',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
        ),
      );
      await tester.pumpAndSettle();

      // Hide HUD with Escape
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_root');

      // Blind zap down -> ch-2, HUD stays hidden
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(find.text('02'), findsAtLeastNWidgets(1));

      // Press ArrowRight -> reveals HUD AND moves focus into shelf primary control
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_shelf_primary');

      // Pressing Select now interacts with Anterior button and zaps back to ch-1
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Canal 01'), findsOneWidget);
    },
  );

  testWidgets(
    'closing LiveGuideOverlay via Cerrar restores focus to shelf without freezing D-Pad',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      when(() => repo.resolveStream('ch-1'))
          .thenAnswer((_) async => _src(ch1, LiveStreamFormat.hls));
      when(() => repo.resolveStream('ch-2'))
          .thenAnswer((_) async => _src(ch2, LiveStreamFormat.hls));

      await tester.pumpWidget(
        buildApp(
          factory: (uri, formatHint) => _FakeVideoPlayerController(),
        ),
      );
      await tester.pumpAndSettle();

      // Open Guide
      await tester.tap(find.text('Guía completa'));
      await tester.pumpAndSettle();
      expect(find.text('Cerrar'), findsOneWidget);

      // Click Cerrar
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Cerrar'), findsNothing);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'live_tv_shelf_primary');

      // Shelf D-Pad still works immediately after closing Guide
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.text('Canal 02'), findsOneWidget);
    },
  );
}
