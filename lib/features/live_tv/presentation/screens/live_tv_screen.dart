import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/core/widgets/feedback/app_error_view.dart';
import 'package:lisstv_smarttv/core/widgets/layout/tv_top_navbar.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_stream_source.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/controllers/live_tv_controller.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_channel_shelf.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_guide_overlay.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_player_status_overlay.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_zap_toast.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

typedef LiveVideoControllerFactory = VideoPlayerController Function(
  Uri url,
  VideoFormat? formatHint,
);

typedef LiveVideoWidgetBuilder = Widget Function(
  BuildContext context,
  VideoPlayerController controller,
);

class LiveTvScreen extends ConsumerStatefulWidget {
  const LiveTvScreen({
    super.key,
    required this.onNavigateFilter,
    required this.onOpenMyList,
    required this.onOpenSearch,
    required this.onOpenProfile,
    required this.onBack,
    this.controllerFactory,
    this.videoBuilder,
    this.zapDebounceDuration = const Duration(milliseconds: 450),
  });

  final ValueChanged<String?> onNavigateFilter;
  final VoidCallback onOpenMyList;
  final VoidCallback onOpenSearch;
  final Future<void> Function() onOpenProfile;
  final VoidCallback onBack;
  final LiveVideoControllerFactory? controllerFactory;
  final LiveVideoWidgetBuilder? videoBuilder;
  final Duration zapDebounceDuration;

  @override
  ConsumerState<LiveTvScreen> createState() => _LiveTvScreenState();
}

class _LiveTvScreenState extends ConsumerState<LiveTvScreen>
    with WidgetsBindingObserver {
  static const _hudHideDelay = Duration(milliseconds: 4500);
  static const _zapToastDuration = Duration(milliseconds: 2400);

  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'live_tv_root');
  final FocusScopeNode _navbarScopeNode = FocusScopeNode(
    debugLabel: 'live_tv_navbar_scope',
  );
  final FocusNode _navbarPrimaryNode = FocusNode(
    debugLabel: 'live_tv_navbar_primary',
  );
  final FocusScopeNode _shelfScopeNode = FocusScopeNode(
    debugLabel: 'live_tv_shelf_scope',
  );
  final FocusNode _shelfPrimaryNode = FocusNode(
    debugLabel: 'live_tv_shelf_primary',
  );
  final FocusNode _retryFocusNode = FocusNode(debugLabel: 'live_tv_retry');

  VideoPlayerController? _videoController;
  String? _tunedChannelId;
  int _activeSourceIndex = 0;
  final Set<String> _failedSourceIds = {};
  int _playbackGeneration = 0;
  bool _silentRetryAttempted = false;
  bool _isTuning = false;
  bool _isPlaying = false;
  bool _muted = false;
  String? _playerError;

  bool _hudVisible = true;
  bool _guideOpen = false;
  bool _focusSearchOnOpen = false;
  bool _didInitialShelfFocus = false;
  LiveChannel? _zapToastChannel;

  Timer? _hudTimer;
  Timer? _zapToastTimer;
  Timer? _zapDebounceTimer;
  final Map<String, LiveStreamSource> _streamCache = {};

  bool get _shouldKeepHudOpen => _playerError != null || _guideOpen;

  bool get _effectiveHudVisible => _hudVisible || _shouldKeepHudOpen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_setWakelock(true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hudTimer?.cancel();
    _zapToastTimer?.cancel();
    _zapDebounceTimer?.cancel();
    _disposeVideoController(deferNativeRelease: false);
    _rootFocusNode.dispose();
    _navbarScopeNode.dispose();
    _navbarPrimaryNode.dispose();
    _shelfScopeNode.dispose();
    _shelfPrimaryNode.dispose();
    _retryFocusNode.dispose();
    unawaited(_setWakelock(false));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      unawaited(ctrl.pause());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(ctrl.play());
    }
  }

  Future<void> _setWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Safe no-op in tests or unsupported platforms.
    }
  }

  void _disposeVideoController({bool deferNativeRelease = true}) {
    final old = _videoController;
    _videoController = null;
    if (old != null) {
      old.removeListener(_onVideoTick);
      if (deferNativeRelease && widget.controllerFactory == null) {
        if (old.value.isInitialized) {
          unawaited(old.setVolume(0.0));
          unawaited(old.pause());
        }
        unawaited(
          Future<void>.delayed(
            const Duration(milliseconds: 50),
            () => old.dispose(),
          ),
        );
      } else {
        unawaited(old.dispose());
      }
    }
  }

  void _scheduleHudHide() {
    _hudTimer?.cancel();
    _hudTimer = null;
    if (_shouldKeepHudOpen || _isTuning) return;
    _hudTimer = Timer(_hudHideDelay, () {
      if (!mounted || _shouldKeepHudOpen || _isTuning) return;
      setState(() => _hudVisible = false);
      if (_rootFocusNode.canRequestFocus) {
        _rootFocusNode.requestFocus();
      }
    });
  }

  void _focusDefaultVisibleControl() {
    if (!mounted || _guideOpen || !_effectiveHudVisible) return;
    if (_playerError != null &&
        _retryFocusNode.context != null &&
        _retryFocusNode.canRequestFocus) {
      _retryFocusNode.requestFocus();
      return;
    }
    if (_shelfPrimaryNode.context != null &&
        _shelfPrimaryNode.canRequestFocus) {
      _shelfPrimaryNode.requestFocus();
    }
  }

  void _revealHud({bool focusShelf = false}) {
    if (!_hudVisible) {
      setState(() => _hudVisible = true);
    }
    _scheduleHudHide();
    if (focusShelf) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusDefaultVisibleControl();
      });
    }
  }

  void _flashZapToast(LiveChannel channel) {
    _zapToastTimer?.cancel();
    setState(() => _zapToastChannel = channel);
    _zapToastTimer = Timer(_zapToastDuration, () {
      if (!mounted) return;
      setState(() => _zapToastChannel = null);
    });
  }

  void _ensureActiveChannelTuned(LiveChannel? activeChannel) {
    if (activeChannel == null) return;
    if (!_didInitialShelfFocus) {
      _didInitialShelfFocus = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusDefaultVisibleControl();
      });
    }
    if (_tunedChannelId == activeChannel.id) return;
    _tunedChannelId = activeChannel.id;
    _activeSourceIndex = 0;
    _failedSourceIds.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_tuneChannel(activeChannel, isSilentRetry: false, sourceIndex: 0));
    });
  }

  int? _findNextUntriedSourceIndex(LiveChannel channel, int currentIndex) {
    final sources = channel.effectiveSources;
    if (sources.length <= 1) return null;
    for (var offset = 1; offset < sources.length; offset++) {
      final candidateIdx = (currentIndex + offset) % sources.length;
      if (!_failedSourceIds.contains(sources[candidateIdx].id)) {
        return candidateIdx;
      }
    }
    return null;
  }

  Future<void> _tuneChannel(
    LiveChannel channel, {
    required bool isSilentRetry,
    int? sourceIndex,
  }) async {
    final generation = ++_playbackGeneration;
    final sources = channel.effectiveSources;
    final effectiveIndex =
        (sourceIndex ?? _activeSourceIndex).clamp(0, sources.length - 1);
    final activeSignal = sources[effectiveIndex];

    if (!isSilentRetry) {
      _silentRetryAttempted = false;
    }

    _disposeVideoController();
    if (mounted) {
      setState(() {
        _activeSourceIndex = effectiveIndex;
        _isTuning = true;
        _isPlaying = false;
        _playerError = null;
      });
    }

    try {
      LiveStreamSource? source;
      if (!isSilentRetry) {
        final cached = _streamCache[activeSignal.id];
        final expiresAt = cached?.expiresAt;
        final isFresh = cached != null &&
            (expiresAt == null ||
                expiresAt.isAfter(
                  DateTime.now().toUtc().add(const Duration(minutes: 5)),
                ));
        if (isFresh) {
          source = cached;
        }
      } else {
        _streamCache.remove(activeSignal.id);
      }

      if (source == null) {
        final repo = ref.read(liveTvRepositoryProvider);
        source = await repo.resolveStream(activeSignal.id);
        _streamCache[activeSignal.id] = source;
      }

      if (!mounted || generation != _playbackGeneration) return;

      final uri = Uri.tryParse(source.url);
      if (uri == null || !uri.hasScheme) {
        throw const StreamUnavailableFailure('URL de señal en vivo inválida.');
      }

      final formatHint = source.format == LiveStreamFormat.mpegts
          ? VideoFormat.other
          : VideoFormat.hls;

      final controller = widget.controllerFactory != null
          ? widget.controllerFactory!(uri, formatHint)
          : VideoPlayerController.networkUrl(
              uri,
              formatHint: formatHint,
            );

      try {
        await controller.initialize();
        if (!mounted || generation != _playbackGeneration) {
          await controller.dispose();
          return;
        }
        await controller.setVolume(_muted ? 0.0 : 1.0);
        await controller.play();
      } catch (err) {
        await controller.dispose();
        rethrow;
      }

      if (!mounted || generation != _playbackGeneration) {
        await controller.dispose();
        return;
      }

      controller.addListener(_onVideoTick);
      _failedSourceIds.clear();
      setState(() {
        _videoController = controller;
        _isTuning = false;
        _isPlaying = true;
        _playerError = null;
      });
      _scheduleHudHide();
    } catch (err) {
      if (!mounted || generation != _playbackGeneration) return;
      _streamCache.remove(activeSignal.id);
      _failedSourceIds.add(activeSignal.id);

      final nextBackupIdx = _findNextUntriedSourceIndex(channel, effectiveIndex);
      if (nextBackupIdx != null) {
        unawaited(
          _tuneChannel(
            channel,
            isSilentRetry: false,
            sourceIndex: nextBackupIdx,
          ),
        );
        return;
      }

      if (sources.length == 1 && !_silentRetryAttempted) {
        _silentRetryAttempted = true;
        unawaited(
          _tuneChannel(
            channel,
            isSilentRetry: true,
            sourceIndex: effectiveIndex,
          ),
        );
        return;
      }

      final message = err is AppFailure
          ? err.message
          : 'La señal de ${channel.name} no está disponible en este momento.';
      setState(() {
        _isTuning = false;
        _isPlaying = false;
        _playerError = message;
        _hudVisible = true;
      });
      _hudTimer?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _guideOpen) return;
        if (_retryFocusNode.canRequestFocus) {
          _retryFocusNode.requestFocus();
        }
      });
    }
  }

  void _onVideoTick() {
    final ctrl = _videoController;
    if (ctrl == null || !mounted) return;
    final val = ctrl.value;

    if (val.hasError && !_isTuning) {
      final active = ref.read(liveTvControllerProvider).valueOrNull?.activeChannel;
      if (active != null) {
        final sources = active.effectiveSources;
        final safeIdx = _activeSourceIndex.clamp(0, sources.length - 1);
        _failedSourceIds.add(sources[safeIdx].id);
        final nextBackupIdx = _findNextUntriedSourceIndex(active, safeIdx);
        if (nextBackupIdx != null) {
          Future.microtask(() {
            if (mounted) {
              unawaited(
                _tuneChannel(
                  active,
                  isSilentRetry: false,
                  sourceIndex: nextBackupIdx,
                ),
              );
            }
          });
          return;
        }
        if (sources.length == 1 && !_silentRetryAttempted) {
          _silentRetryAttempted = true;
          Future.microtask(() {
            if (mounted) {
              unawaited(
                _tuneChannel(
                  active,
                  isSilentRetry: true,
                  sourceIndex: safeIdx,
                ),
              );
            }
          });
          return;
        }
      }
      if (_playerError == null) {
        setState(() {
          _isPlaying = false;
          _playerError =
              val.errorDescription ?? 'Se interrumpió la transmisión en vivo.';
          _hudVisible = true;
        });
        _hudTimer?.cancel();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _guideOpen) return;
          if (_retryFocusNode.context != null &&
              _retryFocusNode.canRequestFocus) {
            _retryFocusNode.requestFocus();
          }
        });
      }
      return;
    }

    if (val.isPlaying != _isPlaying) {
      setState(() => _isPlaying = val.isPlaying);
      if (val.isPlaying) {
        _scheduleHudHide();
      }
    }
  }

  void _handleSelectChannel(LiveChannel channel, {bool silentHud = false}) {
    _zapDebounceTimer?.cancel();
    ref.read(liveTvControllerProvider.notifier).selectChannel(channel);
    _tunedChannelId = channel.id;
    _activeSourceIndex = 0;
    _failedSourceIds.clear();
    unawaited(_tuneChannel(channel, isSilentRetry: false, sourceIndex: 0));
    if (silentHud) {
      _flashZapToast(channel);
    } else {
      _revealHud();
    }
  }

  void _handleSelectSourceIndex(LiveChannel channel, int index) {
    _zapDebounceTimer?.cancel();
    _failedSourceIds.clear();
    unawaited(_tuneChannel(channel, isSilentRetry: false, sourceIndex: index));
    _revealHud();
  }

  void _zapByOffset(int offset, {bool silentHud = false}) {
    final next = ref.read(liveTvControllerProvider.notifier).zapByOffset(offset);
    if (next == null) return;
    _tunedChannelId = next.id;
    _activeSourceIndex = 0;
    _failedSourceIds.clear();
    _zapDebounceTimer?.cancel();
    if (widget.zapDebounceDuration == Duration.zero) {
      unawaited(_tuneChannel(next, isSilentRetry: false, sourceIndex: 0));
    } else {
      // Update UI & toast immediately, debounce ExoPlayer teardown/init on rapid zaps.
      _playbackGeneration++;
      _disposeVideoController();
      setState(() {
        _isTuning = true;
        _isPlaying = false;
        _playerError = null;
      });
      _zapDebounceTimer = Timer(widget.zapDebounceDuration, () {
        if (!mounted || _tunedChannelId != next.id) return;
        unawaited(_tuneChannel(next, isSilentRetry: false, sourceIndex: 0));
      });
    }
    if (silentHud) {
      _flashZapToast(next);
    } else {
      _revealHud();
    }
  }

  void _toggleMute() {
    final nextMuted = !_muted;
    setState(() => _muted = nextMuted);
    final ctrl = _videoController;
    if (ctrl != null && ctrl.value.isInitialized) {
      unawaited(ctrl.setVolume(nextMuted ? 0.0 : 1.0));
    }
    _revealHud();
  }

  void _openGuide({required bool focusSearch}) {
    _hudTimer?.cancel();
    setState(() {
      _focusSearchOnOpen = focusSearch;
      _guideOpen = true;
      _hudVisible = true;
    });
  }

  void _closeGuide() {
    // Move focus out of LiveGuideOverlay's FocusScope BEFORE unmounting it so
    // Flutter never drops primaryFocus to rootScope (which freezes D-Pad input).
    if (_rootFocusNode.context != null && _rootFocusNode.canRequestFocus) {
      _rootFocusNode.requestFocus();
    }
    setState(() {
      _guideOpen = false;
      _focusSearchOnOpen = false;
      _hudVisible = true;
    });
    _scheduleHudHide();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusDefaultVisibleControl();
    });
  }

  Future<void> _startGuideVoiceSearch() async {
    final spoken = await ref.read(tvLauncherBridgeProvider).startVoiceSearch();
    if (!mounted) return;
    if (spoken != null && spoken.trim().isNotEmpty) {
      ref.read(liveTvControllerProvider.notifier).setSearchQuery(spoken.trim());
    }
  }

  Future<void> _handleOpenProfile() async {
    final ctrl = _videoController;
    final wasPlaying = ctrl != null && ctrl.value.isInitialized && ctrl.value.isPlaying;
    if (wasPlaying) {
      await ctrl.pause();
    }
    await widget.onOpenProfile();
    if (mounted && wasPlaying && _videoController == ctrl) {
      await ctrl.play();
    }
  }

  void _handleNavDestination(TvNavDestination dest) {
    switch (dest) {
      case TvNavDestination.home:
        widget.onNavigateFilter(null);
      case TvNavDestination.movies:
        widget.onNavigateFilter('peliculas');
      case TvNavDestination.series:
        widget.onNavigateFilter('series');
      case TvNavDestination.liveTv:
        break;
      case TvNavDestination.myList:
        widget.onOpenMyList();
    }
  }

  void _handleBackNavigation() {
    if (_guideOpen) {
      _closeGuide();
      return;
    }
    if (_hudVisible && !_shouldKeepHudOpen) {
      _hudTimer?.cancel();
      setState(() => _hudVisible = false);
      if (_rootFocusNode.canRequestFocus) {
        _rootFocusNode.requestFocus();
      }
      return;
    }
    widget.onBack();
  }

  KeyEventResult _handleRootKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (_guideOpen) return KeyEventResult.ignored;

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack) {
      _handleBackNavigation();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.channelUp || key == LogicalKeyboardKey.pageUp) {
      _zapByOffset(-1, silentHud: !_effectiveHudVisible);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.channelDown ||
        key == LogicalKeyboardKey.pageDown) {
      _zapByOffset(1, silentHud: !_effectiveHudVisible);
      return KeyEventResult.handled;
    }

    if (!_effectiveHudVisible) {
      if (key == LogicalKeyboardKey.arrowUp) {
        _zapByOffset(-1, silentHud: true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowDown) {
        _zapByOffset(1, silentHud: true);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.select ||
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.numpadEnter ||
          key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight) {
        _revealHud(focusShelf: true);
        return KeyEventResult.handled;
      }
    } else {
      _scheduleHudHide();
      final primary = FocusManager.instance.primaryFocus;
      final stranded = primary == null ||
          primary == _rootFocusNode ||
          primary == _shelfScopeNode ||
          primary == _navbarScopeNode;
      if (stranded) {
        if (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.select ||
            key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) {
          _focusDefaultVisibleControl();
          return KeyEventResult.handled;
        }
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final liveAsync = ref.watch(liveTvControllerProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackNavigation();
      },
      child: Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _rootFocusNode,
        autofocus: true,
        onKeyEvent: _handleRootKeyEvent,
        child: liveAsync.when(
          loading: () => _buildChromeWrapper(
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.brand),
            ),
          ),
          error: (err, _) => _buildChromeWrapper(
            child: AppErrorView(
              message: err is AppFailure
                  ? err.message
                  : 'No pudimos cargar los canales en vivo. Revisa tu conexión e inténtalo de nuevo.',
              onRetry: () => ref.read(liveTvControllerProvider.notifier).reload(),
            ),
          ),
          data: (liveState) {
            final active = liveState.activeChannel;
            if (active == null) {
              return _buildChromeWrapper(
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 420),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 36,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC13151A),
                      borderRadius: const BorderRadius.all(Radius.circular(20)),
                      border: Border.all(color: const Color(0x14FFFFFF)),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.live_tv_rounded,
                          size: 36,
                          color: AppColors.brand,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Sin canales en vivo configurados',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            _ensureActiveChannelTuned(active);

            return Stack(
              fit: StackFit.expand,
              children: [
                // 1. Full-bleed live video canvas
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (!_guideOpen) _revealHud(focusShelf: true);
                  },
                  child: ColoredBox(
                    color: Colors.black,
                    child: _buildVideoCanvas(),
                  ),
                ),

                // 2. Loading / error status overlay
                if (_isTuning || _playerError != null)
                  LivePlayerStatusOverlay(
                    channel: active,
                    activeSourceIndex: _activeSourceIndex,
                    isLoading: _isTuning,
                    errorMessage: _playerError,
                    retryFocusNode: _retryFocusNode,
                    onRetry: () {
                      _failedSourceIds.clear();
                      unawaited(
                        _tuneChannel(
                          active,
                          isSilentRetry: false,
                          sourceIndex: _activeSourceIndex,
                        ),
                      );
                    },
                    onNextChannel: () => _zapByOffset(1),
                  ),

                // 3. Fading TvTopNavbar
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ExcludeFocus(
                    excluding: !_effectiveHudVisible || _guideOpen,
                    child: IgnorePointer(
                      ignoring: !_effectiveHudVisible || _guideOpen,
                      child: AnimatedOpacity(
                        opacity: _effectiveHudVisible && !_guideOpen ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 240),
                        child: TvTopNavbar(
                          activeDestination: TvNavDestination.liveTv,
                          navbarFocusScopeNode: _navbarScopeNode,
                          primaryFocusNode: _navbarPrimaryNode,
                          onSelectDestination: _handleNavDestination,
                          onOpenSearch: widget.onOpenSearch,
                          onOpenProfile: () => unawaited(_handleOpenProfile()),
                          onMoveDown: () {
                            if (_playerError != null &&
                                _retryFocusNode.context != null &&
                                _retryFocusNode.canRequestFocus) {
                              _retryFocusNode.requestFocus();
                            } else if (_shelfPrimaryNode.context != null &&
                                _shelfPrimaryNode.canRequestFocus) {
                              _shelfPrimaryNode.requestFocus();
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),

                // 4. Blind zap toast (top-left when HUD hidden)
                if (_zapToastChannel != null && !_effectiveHudVisible)
                  Positioned(
                    top: AppConfig.tvOverscanVertical,
                    left: AppConfig.tvOverscanHorizontal,
                    child: LiveZapToast(channel: _zapToastChannel!),
                  ),

                // 5. Apple TV frosted bottom zapping shelf
                LiveChannelShelf(
                  visible: _effectiveHudVisible && !_guideOpen,
                  activeChannel: active,
                  activeSourceIndex: _activeSourceIndex,
                  filteredChannels: liveState.filteredChannels,
                  categories: liveState.categories,
                  selectedCategory: liveState.selectedCategory,
                  favoritesCount: liveState.favoriteIds.length,
                  isActiveFavorite: liveState.isFavorite(active.id),
                  muted: _muted,
                  isFavorite: liveState.isFavorite,
                  shelfFocusScopeNode: _shelfScopeNode,
                  primaryFocusNode: _shelfPrimaryNode,
                  onSelectCategory: (cat) {
                    ref
                        .read(liveTvControllerProvider.notifier)
                        .selectCategory(cat);
                    _revealHud();
                  },
                  onSelectChannel: (ch) =>
                      _handleSelectChannel(ch, silentHud: false),
                  onSelectSourceIndex: (idx) =>
                      _handleSelectSourceIndex(active, idx),
                  onToggleFavorite: (id) {
                    unawaited(
                      ref
                          .read(liveTvControllerProvider.notifier)
                          .toggleFavorite(id),
                    );
                    _revealHud();
                  },
                  onPrevChannel: () => _zapByOffset(-1),
                  onNextChannel: () => _zapByOffset(1),
                  onToggleMute: _toggleMute,
                  onOpenGuide: () => _openGuide(focusSearch: false),
                  onOpenSearch: () => _openGuide(focusSearch: true),
                  onMoveUpToNavbar: () {
                    if (_playerError != null &&
                        _retryFocusNode.context != null &&
                        _retryFocusNode.canRequestFocus) {
                      _retryFocusNode.requestFocus();
                    } else if (_navbarPrimaryNode.context != null &&
                        _navbarPrimaryNode.canRequestFocus) {
                      _navbarScopeNode.requestFocus(_navbarPrimaryNode);
                    }
                  },
                ),

                // 6. Fullscreen guide & native search overlay
                if (_guideOpen)
                  Positioned.fill(
                    child: LiveGuideOverlay(
                      channels: liveState.channels,
                      groupedChannels: liveState.groupedChannels,
                      favoriteChannels: liveState.favoriteChannels,
                      searchResults: liveState.searchResults,
                      activeChannelId: active.id,
                      searchQuery: liveState.searchQuery,
                      focusSearchOnOpen: _focusSearchOnOpen,
                      isFavorite: liveState.isFavorite,
                      onSearchChanged: (q) => ref
                          .read(liveTvControllerProvider.notifier)
                          .setSearchQuery(q),
                      onVoiceSearch: () => unawaited(_startGuideVoiceSearch()),
                      onSelectChannel: (ch) =>
                          _handleSelectChannel(ch, silentHud: false),
                      onToggleFavorite: (id) => unawaited(
                        ref
                            .read(liveTvControllerProvider.notifier)
                            .toggleFavorite(id),
                      ),
                      onClose: _closeGuide,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      ),
    );
  }

  Widget _buildChromeWrapper({required Widget child}) {
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          TvTopNavbar(
            activeDestination: TvNavDestination.liveTv,
            navbarFocusScopeNode: _navbarScopeNode,
            primaryFocusNode: _navbarPrimaryNode,
            onSelectDestination: _handleNavDestination,
            onOpenSearch: widget.onOpenSearch,
            onOpenProfile: () => unawaited(_handleOpenProfile()),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildVideoCanvas() {
    final ctrl = _videoController;
    if (ctrl == null || !ctrl.value.isInitialized) {
      return const SizedBox.expand();
    }
    if (widget.videoBuilder != null) {
      return widget.videoBuilder!(context, ctrl);
    }
    final size = ctrl.value.size;
    final aspect =
        (size.width > 0 && size.height > 0) ? size.width / size.height : 16 / 9;
    return RepaintBoundary(
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: VideoPlayer(ctrl),
        ),
      ),
    );
  }
}
