import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/error/app_failure.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/presentation/controllers/detail_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/features/player/data/local_hls_prefetch_proxy.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/alternate_provider.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/buffer_cushion_policy.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_preferences_controller.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_progress_sync.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_recovery_policy.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/player_controller.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/next_episode_banner.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_controls_overlay.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_episodes_drawer.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_error_overlay.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_providers_drawer.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/seek_feedback_badge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class PlayerScreen extends ConsumerStatefulWidget {
  const PlayerScreen({
    super.key,
    required this.request,
    required this.onBack,
    this.needsHydration = false,
  });

  final PlaybackRequest request;
  final VoidCallback onBack;
  final bool needsHydration;

  @override
  ConsumerState<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends ConsumerState<PlayerScreen>
    with WidgetsBindingObserver {
  static const _controlsHideDuration = Duration(milliseconds: 2800);
  static const _seekDebounceDuration = Duration(milliseconds: 250);
  static const _seekFeedbackDuration = Duration(milliseconds: 950);
  static const _autoPlayTriggerRemainingSeconds = 15.0;
  static const _autoPlayCountdownTotal = 10;
  static const _maxConsecutiveDeadSegmentSkips = 3;
  static const _maxTotalDeadSegmentSkipsBeforeFallback = 2;
  static const _deadSegmentSkipOffsetSec = 0.15;
  static const _deadSegmentEofGuardMs = 250;

  VideoPlayerController? _videoController;
  LocalHlsPrefetchProxy? _hlsProxy;
  PlaybackProgressSync? _progressSync;
  PlaybackRequest? _activeRequest;
  StreamSource? _streamSource;
  String? _activeUrl;
  final PlaybackRecoveryPolicy _recoveryPolicy = PlaybackRecoveryPolicy();
  final BufferCushionPolicy _bufferPolicy = BufferCushionPolicy();
  bool _usingFallback = false;
  bool _loading = true;
  bool _showControls = true;
  bool _muted = false;
  bool _userPaused = false;
  bool _isCushioning = false;
  String? _bufferingMessage;
  bool _hasFlushedOnExit = false;
  bool _exiting = false;
  bool _handlingPlaybackError = false;
  int _consecutiveDeadSegmentSkips = 0;
  int _totalDeadSegmentSkips = 0;
  int? _lastSkippedSegmentIdx;
  bool _didFocusNextBanner = false;
  String? _error;
  Timer? _hideTimer;
  Timer? _seekDebounceTimer;
  Timer? _seekFeedbackTimer;
  Timer? _rebufferSampleTimer;
  Timer? _autoPlayTimer;
  Duration? _pendingSeekTarget;
  int _seekFeedbackDelta = 0;
  int? _autoPlayCountdown;
  bool _autoPlayCancelled = false;
  bool _showEpisodesDrawer = false;
  bool _loadingEpisodes = false;
  String? _episodesError;
  MediaDetail? _cachedDetail;
  String? _cachedDetailBaseLink;
  bool _resumeAfterEpisodesDrawer = false;
  bool _showProvidersDrawer = false;
  bool _loadingAlternatives = false;
  bool _hasSearchedAlternatives = false;
  List<AlternateProviderItem> _alternatives = const [];
  String? _alternativesError;
  String? _resolvingAlternateProvider;
  String? _activeAlternateProvider;
  Map<String, String> _alternateItemErrors = const {};
  bool _resumeAfterProvidersDrawer = false;
  int _alternativesSearchGen = 0;
  final FocusNode _rootFocusNode = FocusNode(debugLabel: 'player_root');
  final FocusNode _playFocusNode = FocusNode(debugLabel: 'player_play_btn');
  final FocusNode _retryFocusNode = FocusNode(debugLabel: 'player_retry_btn');
  final FocusNode _nextEpisodeFocusNode = FocusNode(
    debugLabel: 'player_next_episode_btn',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WakelockPlus.enable();
    _loadSession(widget.request, needsHydration: widget.needsHydration);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideTimer?.cancel();
    _seekDebounceTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _rebufferSampleTimer?.cancel();
    _autoPlayTimer?.cancel();
    _videoController?.removeListener(_onVideoTick);
    _videoController?.dispose();
    unawaited(_hlsProxy?.dispose());
    _rootFocusNode.dispose();
    _playFocusNode.dispose();
    _retryFocusNode.dispose();
    _nextEpisodeFocusNode.dispose();
    WakelockPlus.disable();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _videoController?.pause();
      unawaited(_flushProgress());
    }
  }

  Future<void> _loadSession(
    PlaybackRequest request, {
    bool needsHydration = false,
  }) async {
    _recoveryPolicy.reset(initialPositionSeconds: request.startTime);
    _bufferPolicy.reset();
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    setState(() {
      _loading = true;
      _error = null;
      _usingFallback = false;
      _handlingPlaybackError = false;
      _didFocusNextBanner = false;
      _userPaused = false;
      _isCushioning = false;
      _bufferingMessage = null;
      _autoPlayCountdown = null;
      _autoPlayCancelled = false;
      _showEpisodesDrawer = false;
      _resumeAfterEpisodesDrawer = false;
      _showProvidersDrawer = false;
      _resumeAfterProvidersDrawer = false;
      _loadingAlternatives = false;
      _hasSearchedAlternatives = false;
      _alternatives = const [];
      _alternativesError = null;
      _resolvingAlternateProvider = null;
      _activeAlternateProvider = null;
      _alternateItemErrors = const {};
    });

    try {
      var hydratedRequest = request;
      if (needsHydration) {
        hydratedRequest = await ref
            .read(playbackSessionResolverProvider)
            .hydrateRequest(request);
      }
      if (!mounted) return;
      _activeRequest = hydratedRequest;
      if (hydratedRequest.startTime > _recoveryPolicy.lastKnownPositionSeconds) {
        _recoveryPolicy.recordProgress(hydratedRequest.startTime);
      }
      _progressSync = PlaybackProgressSync(
        item: hydratedRequest.toContinueWatchingItem(),
        continueRepo: ref.read(continueWatchingRepositoryProvider),
        tvBridge: ref.read(tvLauncherBridgeProvider),
      );

      final session = await ref.read(playbackSessionResolverProvider).resolve(
            hydratedRequest,
            needsHydration: false,
          );
      if (!mounted) return;
      _activeRequest = session.request;
      _streamSource = session.source;
      if (session.request.startTime > _recoveryPolicy.lastKnownPositionSeconds) {
        _recoveryPolicy.recordProgress(session.request.startTime);
      }
      _progressSync = PlaybackProgressSync(
        item: session.request.toContinueWatchingItem(),
        continueRepo: ref.read(continueWatchingRepositoryProvider),
        tvBridge: ref.read(tvLauncherBridgeProvider),
      );

      final primary = session.source.primaryUrl;
      final fallback = session.source.resolvedFallbackUrl;
      if (primary != null) {
        await _initVideo(primary, session.source.effectiveHeaders,
            startSeconds: session.request.startTime);
      } else if (fallback != null) {
        _usingFallback = true;
        await _initVideo(fallback, session.source.effectiveHeaders,
            startSeconds: session.request.startTime);
      } else {
        throw const StreamUnavailableFailure(
          'No se encontró ninguna fuente reproducible.',
        );
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _error = failure.message);
        _focusRetryButton();
        unawaited(_loadAlternatives());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Error al iniciar la reproducción.');
        _focusRetryButton();
        unawaited(_loadAlternatives());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isHlsUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('m3u8') ||
        lower.contains('/api/video/m3u8') ||
        lower.contains('.txt') ||
        lower.contains('master.') ||
        lower.contains('index.');
  }

  Future<void> _releaseCurrentController() async {
    _seekDebounceTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _rebufferSampleTimer?.cancel();
    _rebufferSampleTimer = null;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    _autoPlayCountdown = null;
    _pendingSeekTarget = null;
    _seekFeedbackDelta = 0;
    _bufferPolicy.reset();
    _isCushioning = false;
    _bufferingMessage = null;
    final oldProxy = _hlsProxy;
    _hlsProxy = null;
    final old = _videoController;
    if (old != null) {
      _videoController = null;
      old.removeListener(_onVideoTick);
      if (mounted) setState(() {});
      try {
        await old.pause();
      } catch (_) {}
      try {
        await old.dispose();
      } catch (_) {}
    }
    try {
      await oldProxy?.dispose();
    } catch (_) {}
  }

  Future<void> _initVideo(
    String url,
    Map<String, String> headers, {
    double startSeconds = 0,
    VideoFormat? formatOverride,
    bool allowPrefetchProxy = true,
    bool allowFallbackSwitch = true,
  }) async {
    await _releaseCurrentController();
    if (!mounted) return;

    _activeUrl = url;
    final isHls = formatOverride == VideoFormat.hls || _isHlsUrl(url);
    var playbackUri = Uri.parse(url);
    var effectiveHeaders = headers;
    final effectiveProvider = resolvePlaybackProvider(
      primary: _activeRequest?.provider,
      fallback: widget.request.provider,
      primaryContext: _activeRequest?.context,
      fallbackContext: widget.request.context,
    );
    final useLocalProxy = allowPrefetchProxy &&
        shouldUseLocalHlsProxy(
          url: url,
          source: _streamSource,
          provider: effectiveProvider,
        );

    if (isHls && useLocalProxy) {
      _consecutiveDeadSegmentSkips = 0;
      _totalDeadSegmentSkips = 0;
      _lastSkippedSegmentIdx = null;
      final proxy = LocalHlsPrefetchProxy(
        preferMaxQuality: true,
        prefetchAhead: 10,
        maxCachedSegments: 28,
        maxCacheBytes: 80 * 1024 * 1024,
        maxConcurrentPrefetches: 3,
        onUnrecoverableSegment: _handleUnrecoverableSegment,
        onSegmentServed: _handleSegmentServed,
      );
      final localUri = await proxy.start(
        manifestUri: playbackUri,
        headers: headers,
      );
      if (!mounted) {
        await proxy.dispose();
        return;
      }
      if (localUri != null) {
        _hlsProxy = proxy;
        playbackUri = localUri;
        effectiveHeaders = const {};
      }
    }

    final formatHint = formatOverride ?? (isHls ? VideoFormat.hls : null);
    final controller = VideoPlayerController.networkUrl(
      playbackUri,
      formatHint: formatHint,
      httpHeaders: effectiveHeaders,
    );

    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      _videoController = controller;
      if (startSeconds > 0) {
        await controller.seekTo(Duration(seconds: startSeconds.floor()));
      }
      await controller.setVolume(_muted ? 0.0 : 1.0);
      controller.addListener(_onVideoTick);

      final proxy = _hlsProxy;
      if (proxy != null && !_exiting && !_userPaused) {
        final prefs = ref.read(playbackPreferencesProvider).valueOrNull ??
            const PlaybackPreferences();
        if (mounted) {
          setState(() {
            _isCushioning = true;
            _bufferingMessage = 'Preparando reproducción fluida...';
          });
        }
        await proxy.waitForBufferCushion(
          minSegments: prefs.startupMinSegments,
          minSeconds: prefs.startupMinSeconds,
          maxWait: prefs.startupMaxWait,
        );
        if (mounted) {
          setState(() {
            _isCushioning = false;
            _bufferingMessage = null;
          });
        }
      }

      if (!mounted ||
          _exiting ||
          _userPaused ||
          _videoController != controller) {
        return;
      }

      await controller.play();
      _scheduleControlsHide(forceSchedule: true);
      if (mounted) {
        setState(() => _showControls = true);
        _focusPlayButton();
      }
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      if (_hlsProxy != null) {
        // Retry directly without the local prefetch proxy if proxy playback failed.
        await _initVideo(
          url,
          headers,
          startSeconds: startSeconds,
          formatOverride: formatHint,
          allowPrefetchProxy: false,
          allowFallbackSwitch: allowFallbackSwitch,
        );
        return;
      }
      if (formatHint == null) {
        // Retry as HLS in case an opaque CDN URL serves an m3u8 playlist.
        await _initVideo(
          url,
          headers,
          startSeconds: startSeconds,
          formatOverride: VideoFormat.hls,
          allowPrefetchProxy: allowPrefetchProxy,
          allowFallbackSwitch: allowFallbackSwitch,
        );
        return;
      }
      final fallback = _streamSource?.resolvedFallbackUrl;
      if (allowFallbackSwitch &&
          !_usingFallback &&
          fallback != null &&
          fallback != url) {
        _usingFallback = true;
        await _initVideo(fallback, headers, startSeconds: startSeconds);
      } else {
        rethrow;
      }
    }
  }

  void _onVideoTick() {
    final controller = _videoController;
    if (controller == null) return;
    if (controller.value.hasError && !_handlingPlaybackError) {
      _handlingPlaybackError = true;
      unawaited(_handleRuntimeError());
      return;
    }
    if (!controller.value.isInitialized) return;
    final pos = controller.value.position.inMilliseconds / 1000.0;
    final dur = controller.value.duration.inMilliseconds / 1000.0;
    _recoveryPolicy.recordProgress(pos);
    _progressSync?.onProgress(currentTime: pos, duration: dur);
    _evaluateRebufferHysteresis(controller);
    _evaluateAutoPlayCountdown(positionSeconds: pos, durationSeconds: dur);
    if (_showControls &&
        controller.value.isPlaying &&
        (_hideTimer == null || !_hideTimer!.isActive)) {
      _scheduleControlsHide(forceSchedule: true);
    }
    if (mounted) setState(() {});
  }

  void _handleSegmentServed(int variantIdx, int segmentIdx) {
    if (_lastSkippedSegmentIdx == null || segmentIdx > _lastSkippedSegmentIdx!) {
      _consecutiveDeadSegmentSkips = 0;
      _lastSkippedSegmentIdx = null;
    }
  }

  void _handleUnrecoverableSegment(
    int variantIdx,
    int segmentIdx,
    double startSec,
    double durationSec,
  ) {
    if (!mounted || _exiting) return;
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    if (_lastSkippedSegmentIdx == segmentIdx) return;
    if (_consecutiveDeadSegmentSkips >= _maxConsecutiveDeadSegmentSkips) return;

    // If this server already dropped multiple segments in the same stream,
    // switch to fallbackUrl at the current position instead of skipping repeatedly.
    final fallbackUrl = _streamSource?.resolvedFallbackUrl;
    final hasDistinctFallback = !_usingFallback &&
        fallbackUrl != null &&
        fallbackUrl != _activeUrl &&
        fallbackUrl != _streamSource?.primaryUrl;
    if (hasDistinctFallback &&
        !_handlingPlaybackError &&
        _totalDeadSegmentSkips + 1 >= _maxTotalDeadSegmentSkipsBeforeFallback) {
      _handlingPlaybackError = true;
      final resumeAt = controller.value.position.inMilliseconds / 1000.0;
      unawaited(_switchToFallbackStream(fallbackUrl, resumeAt: resumeAt));
      return;
    }

    final nextSec = startSec + durationSec + _deadSegmentSkipOffsetSec;
    final nextMs = (nextSec * 1000).round();
    final totalDurationMs = controller.value.duration.inMilliseconds;
    if (totalDurationMs > 0 &&
        nextMs >= totalDurationMs - _deadSegmentEofGuardMs) {
      return;
    }

    _lastSkippedSegmentIdx = segmentIdx;
    _consecutiveDeadSegmentSkips += 1;
    _totalDeadSegmentSkips += 1;
    unawaited(
      controller.seekTo(Duration(milliseconds: nextMs)).catchError((_) {}),
    );
    if (!_userPaused && !_isCushioning) {
      unawaited(controller.play().catchError((_) {}));
    }
  }

  Future<void> _switchToFallbackStream(
    String fallbackUrl, {
    required double resumeAt,
  }) async {
    try {
      _usingFallback = true;
      if (mounted) {
        setState(() {
          _loading = true;
          _bufferingMessage = 'Cambiando a servidor de respaldo...';
        });
      }
      await _initVideo(
        fallbackUrl,
        _streamSource?.effectiveHeaders ?? const {},
        startSeconds: resumeAt,
        allowFallbackSwitch: false,
      );
      if (mounted) {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) {
        await _handleRuntimeError();
      }
    } finally {
      _handlingPlaybackError = false;
    }
  }

  void _evaluateAutoPlayCountdown({
    required double positionSeconds,
    required double durationSeconds,
  }) {
    final prefs = ref.read(playbackPreferencesProvider).valueOrNull ??
        const PlaybackPreferences();
    if (!prefs.autoPlayNextEpisode ||
        _loading ||
        _error != null ||
        _exiting ||
        _showEpisodesDrawer ||
        _autoPlayCancelled ||
        _activeRequest?.next == null ||
        durationSeconds <= 0) {
      return;
    }

    final remaining = durationSeconds - positionSeconds;
    if (remaining <= _autoPlayTriggerRemainingSeconds) {
      if (_autoPlayTimer == null) {
        _startAutoPlayCountdown();
      }
    } else if (_autoPlayTimer != null &&
        remaining > _autoPlayTriggerRemainingSeconds + 5.0) {
      _autoPlayTimer?.cancel();
      _autoPlayTimer = null;
      _autoPlayCountdown = null;
    }
  }

  void _startAutoPlayCountdown() {
    _autoPlayTimer?.cancel();
    _autoPlayCountdown = _autoPlayCountdownTotal;
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _exiting || _autoPlayCancelled || _showEpisodesDrawer) {
        timer.cancel();
        _autoPlayTimer = null;
        return;
      }
      final nextCount = (_autoPlayCountdown ?? 1) - 1;
      if (nextCount <= 0) {
        timer.cancel();
        _autoPlayTimer = null;
        setState(() => _autoPlayCountdown = null);
        _playNextEpisode();
        return;
      }
      setState(() => _autoPlayCountdown = nextCount);
    });
  }

  void _cancelAutoPlay() {
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    setState(() {
      _autoPlayCancelled = true;
      _autoPlayCountdown = null;
    });
  }

  bool get _isSeries {
    final req = _activeRequest ?? widget.request;
    if (req.next != null) return true;
    if (req.context?['season'] != null) return true;
    return RegExp(r'#s\d+-e\d+', caseSensitive: false)
        .hasMatch(req.normalizedLink);
  }

  double _computeBufferedSeconds(
    VideoPlayerController? controller,
    double positionSec,
    double durationSec,
  ) {
    if (controller == null || !controller.value.isInitialized || durationSec <= 0) {
      return 0.0;
    }
    var exoBuffered = 0.0;
    for (final range in controller.value.buffered) {
      final endSec = range.end.inMilliseconds / 1000.0;
      if (endSec > exoBuffered) exoBuffered = endSec;
    }
    final proxyAhead = _hlsProxy?.cachedAheadSeconds ?? 0.0;
    final proxyBuffered = positionSec + proxyAhead;
    final combined = exoBuffered > proxyBuffered ? exoBuffered : proxyBuffered;
    return combined.clamp(0.0, durationSec);
  }

  void _openEpisodesDrawer() {
    if (!_isSeries || _showEpisodesDrawer) return;
    _autoPlayTimer?.cancel();
    _autoPlayTimer = null;
    _hideTimer?.cancel();
    final controller = _videoController;
    _resumeAfterEpisodesDrawer = controller?.value.isPlaying ?? false;
    if (_resumeAfterEpisodesDrawer) {
      unawaited(controller?.pause());
    }
    setState(() {
      _showEpisodesDrawer = true;
      _showControls = false;
      _autoPlayCountdown = null;
    });

    final baseLink =
        (_activeRequest ?? widget.request).normalizedLink.split('#').first;
    if (_cachedDetail == null || _cachedDetailBaseLink != baseLink) {
      unawaited(_loadEpisodesForDrawer(baseLink));
    }
  }

  Future<void> _loadEpisodesForDrawer(String baseLink) async {
    setState(() {
      _loadingEpisodes = true;
      _episodesError = null;
    });
    final effectiveProvider = resolvePlaybackProvider(
      primary: _activeRequest?.provider,
      fallback: widget.request.provider,
      primaryContext: _activeRequest?.context,
      fallbackContext: widget.request.context,
    );
    try {
      final detail = await ref
          .read(detailRepositoryProvider)
          .getDetail(baseLink, provider: effectiveProvider);
      if (!mounted) return;
      setState(() {
        _cachedDetail = detail;
        _cachedDetailBaseLink = baseLink;
        _loadingEpisodes = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingEpisodes = false;
        _episodesError = 'No se pudieron cargar los episodios.';
      });
    }
  }

  void _closeEpisodesDrawer() {
    if (!_showEpisodesDrawer) return;
    final shouldResume =
        _resumeAfterEpisodesDrawer && !_userPaused && !_exiting;
    _resumeAfterEpisodesDrawer = false;
    setState(() => _showEpisodesDrawer = false);
    if (shouldResume) {
      unawaited(_videoController?.play());
    }
    if (_rootFocusNode.canRequestFocus) {
      _rootFocusNode.requestFocus();
    }
  }

  void _selectEpisodeFromDrawer(Episode ep) {
    final detail = _cachedDetail;
    final baseReq = _activeRequest ?? widget.request;
    if (ep.link == baseReq.normalizedLink) {
      _closeEpisodesDrawer();
      return;
    }

    final controller = _videoController;
    final initialized = controller?.value.isInitialized ?? false;
    final pos =
        initialized ? controller!.value.position.inMilliseconds / 1000.0 : 0.0;
    final dur =
        initialized ? controller!.value.duration.inMilliseconds / 1000.0 : 0.0;
    final sync = _progressSync;
    final continueNotifier =
        ref.read(continueWatchingControllerProvider.notifier);

    if (initialized && sync != null) {
      unawaited(
        sync
            .onProgress(currentTime: pos, duration: dur, force: true)
            .then((_) => continueNotifier.refresh())
            .catchError((_) {}),
      );
    }

    final seriesTitle =
        (detail != null && detail.title.isNotEmpty) ? detail.title : (baseReq.title?.split(' - ').first ?? '');
    final epProvider = (ep.context?['provider'] as String?) ??
        detail?.provider ??
        baseReq.provider;
    final nextChain = detail != null
        ? buildNextEpisodeChain(
            seriesTitle: seriesTitle,
            seasons: detail.seasons,
            current: ep,
            provider: epProvider,
            backgroundImage: detail.backgroundImage ?? baseReq.backgroundImage,
          )
        : null;
    final mergedContext = <String, dynamic>{
      ...?detail?.context,
      ...?ep.context,
    };

    final nextRequest = PlaybackRequest(
      link: ep.link,
      title: seriesTitle.isNotEmpty ? '$seriesTitle - ${ep.title}' : ep.title,
      image: ep.image.isNotEmpty ? ep.image : (detail?.image ?? baseReq.image),
      backgroundImage: detail?.backgroundImage ?? baseReq.backgroundImage,
      provider: epProvider,
      context: mergedContext.isNotEmpty ? mergedContext : null,
      startTime: 0,
      next: nextChain,
    );

    _hideTimer?.cancel();
    _resumeAfterEpisodesDrawer = false;
    setState(() {
      _showEpisodesDrawer = false;
      _loading = true;
      _error = null;
    });
    unawaited(
      _releaseCurrentController().then((_) {
        if (!mounted) return;
        _loadSession(nextRequest, needsHydration: false);
      }),
    );
  }

  void _evaluateRebufferHysteresis(VideoPlayerController controller) {
    final proxy = _hlsProxy;
    if (proxy == null ||
        _loading ||
        _handlingPlaybackError ||
        _error != null ||
        _exiting ||
        _userPaused ||
        _isCushioning ||
        !controller.value.isInitialized) {
      _rebufferSampleTimer?.cancel();
      _rebufferSampleTimer = null;
      return;
    }

    final shouldTrigger = _bufferPolicy.evaluateTick(
      isBuffering: controller.value.isBuffering,
      userPaused: _userPaused,
      isCushioning: _isCushioning,
      cachedAheadSegments: proxy.cachedAheadSegments,
      now: DateTime.now(),
    );

    if (shouldTrigger) {
      _rebufferSampleTimer?.cancel();
      _rebufferSampleTimer = null;
      unawaited(_runRebufferHysteresis(controller, proxy));
      return;
    }

    if (controller.value.isBuffering && proxy.cachedAheadSegments < 1) {
      _rebufferSampleTimer ??= Timer.periodic(
        const Duration(milliseconds: 500),
        (_) {
          if (!mounted || _videoController != controller) {
            _rebufferSampleTimer?.cancel();
            _rebufferSampleTimer = null;
            return;
          }
          _evaluateRebufferHysteresis(controller);
        },
      );
    } else {
      _rebufferSampleTimer?.cancel();
      _rebufferSampleTimer = null;
    }
  }

  Future<void> _runRebufferHysteresis(
    VideoPlayerController controller,
    LocalHlsPrefetchProxy proxy,
  ) async {
    if (_isCushioning || _exiting || _userPaused) return;
    if (mounted) {
      setState(() {
        _isCushioning = true;
        _bufferingMessage = 'Cargando buffer...';
      });
    }
    try {
      await controller.pause();
      await proxy.waitForBufferCushion(
        minSegments: BufferCushionPolicy.rebufferMinSegments,
        minSeconds: BufferCushionPolicy.rebufferMinSeconds,
        maxWait: BufferCushionPolicy.rebufferMaxWait,
      );
    } catch (_) {
      // Ignore transient pause/wait errors; resume check below guards state.
    } finally {
      _bufferPolicy.markRebufferCompleted(DateTime.now());
      if (mounted) {
        setState(() {
          _isCushioning = false;
          _bufferingMessage = null;
        });
      }
    }

    if (mounted &&
        !_exiting &&
        !_userPaused &&
        !_handlingPlaybackError &&
        _error == null &&
        _videoController == controller) {
      await controller.play();
    }
  }

  Future<void> _handleRuntimeError() async {
    try {
      while (mounted) {
        final fallback = _streamSource?.resolvedFallbackUrl;
        final hasDistinctFallback =
            fallback != null && fallback != _streamSource?.primaryUrl;
        final action = _recoveryPolicy.nextAction(
          usingProxy: _hlsProxy != null,
          hasDistinctFallback: hasDistinctFallback,
          usingFallback: _usingFallback,
        );
        final resumeAt = _recoveryPolicy.lastKnownPositionSeconds;

        switch (action) {
          case PlaybackRecoveryAction.retryDirectWithoutProxy:
            final url = _activeUrl ??
                (_usingFallback
                    ? _streamSource?.resolvedFallbackUrl
                    : _streamSource?.primaryUrl);
            if (url == null) continue;
            if (mounted) setState(() => _loading = true);
            try {
              await _initVideo(
                url,
                _streamSource?.effectiveHeaders ?? const {},
                startSeconds: resumeAt,
                allowPrefetchProxy: false,
                allowFallbackSwitch: false,
              );
              if (mounted) setState(() => _loading = false);
              return;
            } catch (_) {
              continue;
            }

          case PlaybackRecoveryAction.reResolveSession:
            final baseRequest =
                (_activeRequest ?? widget.request).copyWith(startTime: resumeAt);
            if (mounted) setState(() => _loading = true);
            try {
              final session =
                  await ref.read(playbackSessionResolverProvider).resolve(
                        baseRequest,
                        needsHydration: false,
                      );
              if (!mounted) return;
              _activeRequest = session.request;
              _streamSource = session.source;
              final refreshedPrimary = session.source.primaryUrl;
              final refreshedFallback = session.source.resolvedFallbackUrl;
              final url = refreshedPrimary ?? refreshedFallback;
              if (url == null) continue;
              _usingFallback = refreshedPrimary == null;
              await _initVideo(
                url,
                session.source.effectiveHeaders,
                startSeconds: resumeAt,
                allowPrefetchProxy: false,
                allowFallbackSwitch: false,
              );
              if (mounted) setState(() => _loading = false);
              return;
            } catch (_) {
              continue;
            }

          case PlaybackRecoveryAction.switchToFallback:
            if (fallback == null || _usingFallback) continue;
            if (mounted) {
              setState(() {
                _usingFallback = true;
                _loading = true;
              });
            }
            try {
              await _initVideo(
                fallback,
                _streamSource?.effectiveHeaders ?? const {},
                startSeconds: resumeAt,
                allowFallbackSwitch: false,
              );
              if (mounted) setState(() => _loading = false);
              return;
            } catch (_) {
              continue;
            }

          case PlaybackRecoveryAction.giveUp:
            if (mounted) {
              setState(() {
                _loading = false;
                _error = 'Se interrumpió la reproducción del video.';
              });
              _focusRetryButton();
              unawaited(_loadAlternatives());
            }
            return;
        }
      }
    } finally {
      _handlingPlaybackError = false;
    }
  }

  Future<void> _flushProgress({bool isExit = false}) async {
    if (isExit) {
      if (_hasFlushedOnExit) return;
      _hasFlushedOnExit = true;
    }
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    final pos = controller.value.position.inMilliseconds / 1000.0;
    final dur = controller.value.duration.inMilliseconds / 1000.0;
    final sync = _progressSync;
    final continueNotifier =
        ref.read(continueWatchingControllerProvider.notifier);
    await sync?.onProgress(currentTime: pos, duration: dur, force: true);
    await continueNotifier.refresh();
  }

  void _exitPlayer() {
    if (_exiting) return;
    _exiting = true;
    final controller = _videoController;
    final initialized = controller?.value.isInitialized ?? false;
    final pos =
        initialized ? controller!.value.position.inMilliseconds / 1000.0 : 0.0;
    final dur =
        initialized ? controller!.value.duration.inMilliseconds / 1000.0 : 0.0;
    final sync = _progressSync;
    final continueNotifier =
        ref.read(continueWatchingControllerProvider.notifier);

    unawaited(controller?.pause());
    if (initialized && !_hasFlushedOnExit && sync != null) {
      _hasFlushedOnExit = true;
      unawaited(
        sync
            .onProgress(currentTime: pos, duration: dur, force: true)
            .then((_) => continueNotifier.refresh())
            .catchError((_) {}),
      );
    }
    if (mounted) widget.onBack();
  }

  void _focusPlayButton() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_showControls) return;
      if (_playFocusNode.canRequestFocus) {
        _playFocusNode.requestFocus();
      }
    });
  }

  void _focusRetryButton() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _error == null) return;
      if (_retryFocusNode.canRequestFocus) {
        _retryFocusNode.requestFocus();
      }
    });
  }

  void _hideControls() {
    if (!_showControls) return;
    setState(() => _showControls = false);
    if (_nextEpisodeFocusNode.context != null &&
        _nextEpisodeFocusNode.canRequestFocus) {
      _nextEpisodeFocusNode.requestFocus();
    } else if (_rootFocusNode.canRequestFocus) {
      _rootFocusNode.requestFocus();
    }
  }

  void _revealControls({
    bool requestPlayFocus = false,
    bool forceSchedule = false,
  }) {
    final wasHidden = !_showControls;
    if (wasHidden) {
      setState(() => _showControls = true);
    }
    if (wasHidden || requestPlayFocus || _rootFocusNode.hasPrimaryFocus) {
      _focusPlayButton();
    }
    _scheduleControlsHide(forceSchedule: forceSchedule);
  }

  void _scheduleControlsHide({bool forceSchedule = false}) {
    _hideTimer?.cancel();
    final playing = _videoController?.value.isPlaying ?? false;
    if (!playing && !forceSchedule) return;
    _hideTimer = Timer(_controlsHideDuration, () {
      if (mounted && (_videoController?.value.isPlaying ?? false)) {
        _hideControls();
      }
    });
  }

  void _togglePlay() {
    _commitPendingSeek();
    final controller = _videoController;
    if (controller == null) return;
    final shouldPause =
        controller.value.isPlaying || (_isCushioning && !_userPaused);
    if (shouldPause) {
      _userPaused = true;
      _rebufferSampleTimer?.cancel();
      _rebufferSampleTimer = null;
      controller.pause();
      _flushProgress();
      _hideTimer?.cancel();
      final wasHidden = !_showControls;
      setState(() => _showControls = true);
      if (wasHidden || _rootFocusNode.hasPrimaryFocus) {
        _focusPlayButton();
      }
    } else {
      _userPaused = false;
      if (!_isCushioning) {
        controller.play();
      }
      _revealControls(forceSchedule: true);
    }
  }

  void _commitPendingSeek() {
    _seekDebounceTimer?.cancel();
    final target = _pendingSeekTarget;
    _pendingSeekTarget = null;
    final controller = _videoController;
    if (target == null || controller == null || !controller.value.isInitialized) {
      return;
    }
    _recoveryPolicy.setResumePosition(target.inMilliseconds / 1000.0);
    unawaited(controller.seekTo(target));
  }

  void _seekBy(int deltaSeconds) {
    final controller = _videoController;
    if (controller == null || !controller.value.isInitialized) return;
    final base = _pendingSeekTarget ?? controller.value.position;
    final target = base + Duration(seconds: deltaSeconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > controller.value.duration ? controller.value.duration : target);

    final sameDirection = (_seekFeedbackDelta >= 0 && deltaSeconds >= 0) ||
        (_seekFeedbackDelta <= 0 && deltaSeconds <= 0);
    final nextDelta =
        sameDirection ? _seekFeedbackDelta + deltaSeconds : deltaSeconds;

    setState(() {
      _pendingSeekTarget = clamped;
      _seekFeedbackDelta = nextDelta;
    });
    _seekFeedbackTimer?.cancel();
    _seekFeedbackTimer = Timer(_seekFeedbackDuration, () {
      if (mounted) setState(() => _seekFeedbackDelta = 0);
    });
    if (_showControls) {
      _scheduleControlsHide();
    }
    _seekDebounceTimer?.cancel();
    _seekDebounceTimer = Timer(_seekDebounceDuration, _commitPendingSeek);
  }

  void _toggleMute() {
    final controller = _videoController;
    if (controller == null) return;
    setState(() => _muted = !_muted);
    controller.setVolume(_muted ? 0.0 : 1.0);
    _revealControls();
  }

  Future<void> _switchToFallback() async {
    final fallback = _streamSource?.resolvedFallbackUrl;
    if (fallback == null || _usingFallback) return;
    final currentPos =
        (_videoController?.value.position.inMilliseconds ?? 0) / 1000.0;
    setState(() {
      _usingFallback = true;
      _loading = true;
    });
    try {
      await _initVideo(
        fallback,
        _streamSource?.effectiveHeaders ?? const {},
        startSeconds: currentPos,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo cargar la fuente alternativa.');
        _focusRetryButton();
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _playNextEpisode() {
    if (_loading) return;
    final next = _activeRequest?.next;
    if (next == null) return;

    final controller = _videoController;
    final initialized = controller?.value.isInitialized ?? false;
    final pos =
        initialized ? controller!.value.position.inMilliseconds / 1000.0 : 0.0;
    final dur =
        initialized ? controller!.value.duration.inMilliseconds / 1000.0 : 0.0;
    final sync = _progressSync;
    final continueNotifier =
        ref.read(continueWatchingControllerProvider.notifier);

    if (initialized && sync != null) {
      unawaited(
        sync
            .onProgress(currentTime: pos, duration: dur, force: true)
            .then((_) => continueNotifier.refresh())
            .catchError((_) {}),
      );
    }

    _hideTimer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });
    final nextRequest = PlaybackRequest.fromContinueWatching(next);
    unawaited(
      _releaseCurrentController().then((_) {
        if (!mounted) return;
        _loadSession(nextRequest, needsHydration: nextRequest.context == null);
      }),
    );
  }

  bool _isSelectKey(LogicalKeyboardKey key) {
    return key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.gameButtonA;
  }

  (int? season, int? episode) _extractEpisodeCoords(PlaybackRequest req) {
    int? parsePos(Object? raw) {
      if (raw is int && raw > 0) return raw;
      if (raw is num && raw > 0) return raw.toInt();
      if (raw is String) {
        final parsed = int.tryParse(raw.trim());
        if (parsed != null && parsed > 0) return parsed;
      }
      return null;
    }

    final hashMatch = RegExp(r'#s(\d+)-e(\d+)', caseSensitive: false)
        .firstMatch(req.normalizedLink);
    final season = parsePos(req.context?['season']) ??
        parsePos(hashMatch?.group(1));
    final episode = parsePos(req.context?['episode']) ??
        parsePos(hashMatch?.group(2));
    return (season, episode);
  }

  Future<void> _loadAlternatives({bool force = false}) async {
    final req = _activeRequest ?? widget.request;
    final rawTitle = (req.title ?? '').trim();
    if (rawTitle.isEmpty) return;
    if (!force && (_loadingAlternatives || _hasSearchedAlternatives)) return;

    final gen = ++_alternativesSearchGen;
    setState(() {
      _loadingAlternatives = true;
      _alternativesError = null;
    });

    try {
      final (season, episode) = _extractEpisodeCoords(req);
      final isSeries = season != null ||
          episode != null ||
          req.normalizedLink.contains('/serie/');
      final currentProvider = resolvePlaybackProvider(
        primary: req.provider,
        primaryContext: req.context,
      );

      final response = await ref.read(streamRepositoryProvider).findAlternatives(
            title: rawTitle,
            type: isSeries ? 'serie' : 'movie',
            excludeProvider: currentProvider,
            season: season,
            episode: episode,
          );
      if (!mounted || gen != _alternativesSearchGen) return;
      setState(() {
        _alternatives = response.alternatives;
        _hasSearchedAlternatives = true;
        _loadingAlternatives = false;
      });
    } on AppFailure catch (failure) {
      if (!mounted || gen != _alternativesSearchGen) return;
      setState(() {
        _alternativesError = failure.message;
        _alternatives = const [];
        _hasSearchedAlternatives = true;
        _loadingAlternatives = false;
      });
    } catch (_) {
      if (!mounted || gen != _alternativesSearchGen) return;
      setState(() {
        _alternativesError = 'No se pudieron consultar otros servidores.';
        _alternatives = const [];
        _hasSearchedAlternatives = true;
        _loadingAlternatives = false;
      });
    }
  }

  void _openProvidersDrawer() {
    if (_showProvidersDrawer) return;
    final controller = _videoController;
    final wasPlaying = controller?.value.isPlaying ?? false;
    _hideTimer?.cancel();
    if (wasPlaying) {
      unawaited(controller?.pause());
    }
    setState(() {
      _showProvidersDrawer = true;
      _showControls = false;
      _resumeAfterProvidersDrawer = wasPlaying;
    });
    if (!_hasSearchedAlternatives && !_loadingAlternatives) {
      unawaited(_loadAlternatives());
    }
  }

  void _closeProvidersDrawer() {
    if (!_showProvidersDrawer) return;
    final shouldResume = _resumeAfterProvidersDrawer;
    setState(() {
      _showProvidersDrawer = false;
      _resumeAfterProvidersDrawer = false;
    });
    if (shouldResume &&
        !_userPaused &&
        _error == null &&
        (_videoController?.value.isInitialized ?? false)) {
      unawaited(_videoController?.play());
      _hideControls();
    } else if (_error == null) {
      _revealControls(requestPlayFocus: true);
    }
  }

  Future<void> _selectAlternateProvider(AlternateProviderItem item) async {
    if (_resolvingAlternateProvider != null) return;
    final baseReq = _activeRequest ?? widget.request;
    final (season, episode) = _extractEpisodeCoords(baseReq);
    final isSeries = season != null && episode != null;

    final controller = _videoController;
    final currentPos = (controller?.value.isInitialized ?? false)
        ? controller!.value.position.inMilliseconds / 1000.0
        : (_recoveryPolicy.lastKnownPositionSeconds > 0
            ? _recoveryPolicy.lastKnownPositionSeconds
            : baseReq.startTime);

    final nextErrors = Map<String, String>.from(_alternateItemErrors)
      ..remove(item.provider);
    setState(() {
      _resolvingAlternateProvider = item.provider;
      _alternateItemErrors = nextErrors;
    });

    try {
      final altRequest = PlaybackRequest(
        link: item.link,
        title: baseReq.title,
        image: baseReq.image,
        backgroundImage: baseReq.backgroundImage,
        provider: item.provider,
        context: item.context,
        startTime: currentPos,
      );

      final source = await ref.read(streamRepositoryProvider).resolveStream(
            altRequest,
            resolveEpisodeFromDetail: isSeries,
            season: season,
            episode: episode,
          );
      if (!mounted) return;

      final primary = source.primaryUrl;
      final fallback = source.resolvedFallbackUrl;
      final chosenUrl = primary ?? fallback;
      if (chosenUrl == null) {
        setState(() {
          _resolvingAlternateProvider = null;
          _alternateItemErrors = {
            ..._alternateItemErrors,
            item.provider: 'No disponible en este servidor',
          };
        });
        return;
      }

      final previousLink = baseReq.normalizedLink;
      final altBaseLink = MediaFormatters.normalizeLink(item.link).split('#').first;
      final updatedLink = isSeries
          ? '$altBaseLink#s$season-e$episode'
          : MediaFormatters.normalizeLink(item.link);
      final updatedContext = <String, dynamic>{
        ...?item.context,
        'provider': item.provider,
        if (isSeries) ...{'season': season, 'episode': episode},
      };
      final updatedRequest = baseReq.copyWith(
        link: updatedLink,
        provider: item.provider,
        context: updatedContext,
        startTime: currentPos,
      );

      _activeRequest = updatedRequest;
      _progressSync = PlaybackProgressSync(
        item: updatedRequest.toContinueWatchingItem(
          currentTime: currentPos,
        ),
        continueRepo: ref.read(continueWatchingRepositoryProvider),
        tvBridge: ref.read(tvLauncherBridgeProvider),
        replacedLink: previousLink != updatedRequest.normalizedLink
            ? previousLink
            : null,
      );
      _streamSource = source;
      _recoveryPolicy.reset(initialPositionSeconds: currentPos);
      _bufferPolicy.reset();
      setState(() {
        _resolvingAlternateProvider = null;
        _activeAlternateProvider = item.provider;
        _usingFallback = primary == null;
        _error = null;
        _showProvidersDrawer = false;
        _resumeAfterProvidersDrawer = false;
        _loading = true;
      });

      await _initVideo(
        chosenUrl,
        source.effectiveHeaders,
        startSeconds: currentPos,
      );
      if (mounted) {
        setState(() => _loading = false);
      }
    } on AppFailure catch (failure) {
      if (!mounted) return;
      final friendly = failure is NotFoundFailure
          ? failure.message
          : 'No disponible en este servidor';
      setState(() {
        _resolvingAlternateProvider = null;
        _loading = false;
        _alternateItemErrors = {
          ..._alternateItemErrors,
          item.provider: friendly,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resolvingAlternateProvider = null;
        _loading = false;
        _alternateItemErrors = {
          ..._alternateItemErrors,
          item.provider: 'No disponible en este servidor',
        };
      });
    }
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (_showEpisodesDrawer || _showProvidersDrawer) {
      return KeyEventResult.ignored;
    }
    if (_error != null) {
      if (event is KeyDownEvent && _rootFocusNode.hasPrimaryFocus) {
        final key = event.logicalKey;
        if (_isSelectKey(key) ||
            key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.arrowDown) {
          _focusRetryButton();
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.mediaPlayPause ||
        key == LogicalKeyboardKey.space) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaPlay &&
        !(_videoController?.value.isPlaying ?? false)) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaPause &&
        ((_videoController?.value.isPlaying ?? false) ||
            (_isCushioning && !_userPaused))) {
      _togglePlay();
      return KeyEventResult.handled;
    }
    final seekStep = (ref.read(playbackPreferencesProvider).valueOrNull ??
            const PlaybackPreferences())
        .seekStepSeconds;
    if (key == LogicalKeyboardKey.mediaFastForward) {
      _seekBy(seekStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.mediaRewind) {
      _seekBy(-seekStep);
      return KeyEventResult.handled;
    }
    if (!_showControls) {
      if (_nextEpisodeFocusNode.hasFocus) {
        if (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.arrowUp) {
          _revealControls(requestPlayFocus: true);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      }
      if (key == LogicalKeyboardKey.arrowLeft) {
        _seekBy(event is KeyRepeatEvent ? -(seekStep * 3) : -seekStep);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight) {
        _seekBy(event is KeyRepeatEvent ? (seekStep * 3) : seekStep);
        return KeyEventResult.handled;
      }
      if (_isSelectKey(key)) {
        _togglePlay();
        return KeyEventResult.handled;
      }
      _revealControls(requestPlayFocus: true);
      return KeyEventResult.handled;
    }
    if (_rootFocusNode.hasPrimaryFocus) {
      if (_isSelectKey(key)) {
        _togglePlay();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.arrowRight ||
          key == LogicalKeyboardKey.arrowUp ||
          key == LogicalKeyboardKey.arrowDown) {
        _focusPlayButton();
        return KeyEventResult.handled;
      }
    }
    _scheduleControlsHide();
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final controller = _videoController;
    final initialized = controller?.value.isInitialized ?? false;
    final positionSec =
        initialized ? controller!.value.position.inMilliseconds / 1000.0 : 0.0;
    final displayPositionSec = _pendingSeekTarget != null
        ? _pendingSeekTarget!.inMilliseconds / 1000.0
        : positionSec;
    final durationSec =
        initialized ? controller!.value.duration.inMilliseconds / 1000.0 : 0.0;
    final remainingSec = durationSec - positionSec;
    final showNextBanner = !_loading &&
        _error == null &&
        initialized &&
        durationSec > 0 &&
        remainingSec <= AppConfig.completionThresholdSeconds &&
        _activeRequest?.next != null;

    if (!showNextBanner && _didFocusNextBanner) {
      _didFocusNextBanner = false;
    } else if (showNextBanner && !_didFocusNextBanner) {
      _didFocusNextBanner = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _nextEpisodeFocusNode.context != null &&
            _nextEpisodeFocusNode.canRequestFocus) {
          _nextEpisodeFocusNode.requestFocus();
        }
      });
    }

    final canSwitchFallback = !_usingFallback &&
        _streamSource?.resolvedFallbackUrl != null &&
        _streamSource?.resolvedFallbackUrl != _streamSource?.primaryUrl;
    final bufferedSeconds =
        _computeBufferedSeconds(controller, displayPositionSec, durationSec);
    final endsAtLabel = MediaFormatters.formatEndsAt(remainingSec);
    final playbackPrefs = ref.watch(playbackPreferencesProvider).valueOrNull ??
        const PlaybackPreferences();
    final activeSeekStep = playbackPrefs.seekStepSeconds;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_showProvidersDrawer) {
          _closeProvidersDrawer();
        } else if (_showEpisodesDrawer) {
          _closeEpisodesDrawer();
        } else if (_autoPlayCountdown != null) {
          _cancelAutoPlay();
        } else if (_showControls && (controller?.value.isPlaying ?? false)) {
          _hideControls();
        } else {
          _exitPlayer();
        }
      },
      child: Focus(
        focusNode: _rootFocusNode,
        autofocus: true,
        onKeyEvent: _handleKey,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (_error != null)
                PlayerErrorOverlay(
                  message: _error!,
                  retryFocusNode: _retryFocusNode,
                  alternatives: _alternatives,
                  loadingAlternatives: _loadingAlternatives,
                  alternativesError: _alternativesError,
                  resolvingProvider: _resolvingAlternateProvider,
                  activeProvider: _activeAlternateProvider,
                  itemErrors: _alternateItemErrors,
                  onSelectAlternative: _selectAlternateProvider,
                  onRetry: () {
                    final base = _activeRequest ?? widget.request;
                    final resumeAt =
                        _recoveryPolicy.lastKnownPositionSeconds > 0
                            ? _recoveryPolicy.lastKnownPositionSeconds
                            : base.startTime;
                    _loadSession(
                      base.copyWith(startTime: resumeAt),
                      needsHydration:
                          _activeRequest == null && widget.needsHydration,
                    );
                  },
                  onBack: widget.onBack,
                )
              else if (_loading || !initialized)
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: AppColors.brand),
                      const SizedBox(height: 16),
                      Text(
                        _bufferingMessage ?? 'Cargando reproducción...',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Center(
                  child: AspectRatio(
                    aspectRatio: controller!.value.aspectRatio > 0
                        ? controller.value.aspectRatio
                        : 16 / 9,
                    child: VideoPlayer(controller),
                  ),
                ),
              if (!_loading && _error == null && initialized && _isCushioning)
                IgnorePointer(
                  child: ColoredBox(
                    color: const Color(0x88000000),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(
                            color: AppColors.brand,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _bufferingMessage ?? 'Cargando buffer...',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (!_loading && _error == null && initialized && _seekFeedbackDelta != 0)
                Positioned(
                  left: _seekFeedbackDelta < 0
                      ? AppConfig.tvOverscanHorizontal + 24
                      : null,
                  right: _seekFeedbackDelta > 0
                      ? AppConfig.tvOverscanHorizontal + 24
                      : null,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: SeekFeedbackBadge(deltaSeconds: _seekFeedbackDelta),
                  ),
                ),
              if (!_loading &&
                  _error == null &&
                  initialized &&
                  !_showEpisodesDrawer &&
                  !_showProvidersDrawer)
                FocusTraversalGroup(
                  policy: ReadingOrderTraversalPolicy(),
                  child: PlayerControlsOverlay(
                    visible: _showControls,
                    title: _activeRequest?.title ?? widget.request.title ?? '',
                    isPlaying: controller!.value.isPlaying,
                    isMuted: _muted,
                    positionSeconds: displayPositionSec,
                    durationSeconds: durationSec,
                    bufferedSeconds: bufferedSeconds,
                    endsAtLabel: endsAtLabel,
                    seekStepSeconds: activeSeekStep,
                    onTogglePlay: _togglePlay,
                    onSeekBack: () => _seekBy(-activeSeekStep),
                    onSeekForward: () => _seekBy(activeSeekStep),
                    onToggleMute: _toggleMute,
                    onBack: _exitPlayer,
                    canOpenEpisodes: _isSeries,
                    onOpenEpisodes: _openEpisodesDrawer,
                    canOpenProviders:
                        ((_activeRequest ?? widget.request).title ?? '')
                            .trim()
                            .isNotEmpty,
                    onOpenProviders: _openProvidersDrawer,
                    canSwitchFallback: canSwitchFallback,
                    onSwitchFallback: _switchToFallback,
                    playButtonFocusNode: _playFocusNode,
                    onMoveRightToNextEpisode: showNextBanner
                        ? () {
                            if (_nextEpisodeFocusNode.context != null &&
                                _nextEpisodeFocusNode.canRequestFocus) {
                              _nextEpisodeFocusNode.requestFocus();
                            }
                          }
                        : null,
                  ),
                ),
              if (showNextBanner &&
                  !_showEpisodesDrawer &&
                  !_showProvidersDrawer)
                Positioned(
                  right: AppConfig.tvOverscanHorizontal,
                  bottom: 130,
                  child: NextEpisodeBanner(
                    focusNode: _nextEpisodeFocusNode,
                    nextTitle: _activeRequest!.next!.title,
                    countdownSeconds: _autoPlayCountdown,
                    totalCountdownSeconds: _autoPlayCountdownTotal,
                    onPlayNext: _playNextEpisode,
                    onCancelAutoPlay: _cancelAutoPlay,
                    onMoveDown: () => _revealControls(requestPlayFocus: true),
                  ),
                ),
              if (_showEpisodesDrawer)
                PlayerEpisodesDrawer(
                  seriesTitle: _cachedDetail?.title.isNotEmpty == true
                      ? _cachedDetail!.title
                      : ((_activeRequest ?? widget.request)
                              .title
                              ?.split(' - ')
                              .first ??
                          'Serie'),
                  seasons: _cachedDetail?.seasons ?? const [],
                  currentEpisodeLink:
                      (_activeRequest ?? widget.request).normalizedLink,
                  fallbackImageUrl: _cachedDetail?.backgroundImage ??
                      _cachedDetail?.image ??
                      (_activeRequest ?? widget.request).backgroundImage ??
                      (_activeRequest ?? widget.request).image,
                  loading: _loadingEpisodes,
                  error: _episodesError,
                  onSelectEpisode: _selectEpisodeFromDrawer,
                  onClose: _closeEpisodesDrawer,
                  onRetry: () {
                    final baseLink = (_activeRequest ?? widget.request)
                        .normalizedLink
                        .split('#')
                        .first;
                    unawaited(_loadEpisodesForDrawer(baseLink));
                  },
                ),
              if (_showProvidersDrawer)
                PlayerProvidersDrawer(
                  contentTitle:
                      (_activeRequest ?? widget.request).title ?? '',
                  alternatives: _alternatives,
                  loading: _loadingAlternatives,
                  error: _alternativesError,
                  resolvingProvider: _resolvingAlternateProvider,
                  activeProvider: _activeAlternateProvider,
                  itemErrors: _alternateItemErrors,
                  onSelect: _selectAlternateProvider,
                  onClose: _closeProvidersDrawer,
                  onRetry: () => unawaited(_loadAlternatives(force: true)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
