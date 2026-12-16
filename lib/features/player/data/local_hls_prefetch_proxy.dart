import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class LocalHlsPrefetchProxy {
  LocalHlsPrefetchProxy({
    this.preferMaxQuality = true,
    this.prefetchAhead = 10,
    this.maxCachedSegments = 28,
    this.maxCacheBytes = 80 * 1024 * 1024,
    this.maxConcurrentPrefetches = 3,
    this.keepBehindSegments = 2,
    this.maxFetchAttempts = 2,
    this.retryBaseDelay = const Duration(milliseconds: 250),
    this.connectionTimeout = const Duration(seconds: 5),
    this.responseHeaderTimeout = const Duration(seconds: 6),
    this.chunkStallTimeout = const Duration(seconds: 5),
    this.onUnrecoverableSegment,
    this.onSegmentServed,
  }) {
    _effectiveConcurrency = _maxAllowedConcurrency;
  }

  final bool preferMaxQuality;
  final int prefetchAhead;
  final int maxCachedSegments;
  final int maxCacheBytes;
  final int maxConcurrentPrefetches;
  final int keepBehindSegments;
  final int maxFetchAttempts;
  final Duration retryBaseDelay;
  final Duration connectionTimeout;
  final Duration responseHeaderTimeout;
  final Duration chunkStallTimeout;
  final void Function(
    int variantIdx,
    int segmentIdx,
    double startSec,
    double durationSec,
  )? onUnrecoverableSegment;
  final void Function(int variantIdx, int segmentIdx)? onSegmentServed;

  HttpServer? _server;
  HttpClient? _httpClient;
  Map<String, String> _headers = const {};
  String _proxyBaseUrl = '';
  String _rewrittenMasterPlaylist = '';
  final List<Uri> _variantUris = [];
  final Map<int, String> _variantPlaylists = {};
  final Map<int, List<Uri>> _variantSegments = {};
  final Map<int, List<double>> _variantSegmentDurations = {};
  final Map<int, Future<String?>> _variantLoadsInFlight = {};
  final LinkedHashMap<_SegmentKey, _CachedSegment> _cache =
      LinkedHashMap<_SegmentKey, _CachedSegment>();
  int _cachedBytes = 0;
  final Map<_SegmentKey, _InFlightPrefetch> _inFlight = {};
  final List<_SegmentKey> _prefetchQueue = [];
  final List<void Function()> _bufferListeners = [];
  int _effectiveConcurrency = 3;
  int _consecutiveFailures = 0;
  int _consecutiveSuccesses = 0;
  int _activeOnMissStreams = 0;
  int _currentAnchorVariantIdx = 0;
  int _currentAnchorSegIdx = -1;
  bool _disposed = false;

  int get _maxAllowedConcurrency =>
      maxConcurrentPrefetches < 1 ? 1 : (maxConcurrentPrefetches > 3 ? 3 : maxConcurrentPrefetches);

  int get port => _server?.port ?? 0;

  int get cachedBytes => _cachedBytes;

  int get effectiveConcurrency => _effectiveConcurrency;

  int get inFlightPrefetchCount => _inFlight.length;

  bool hasInFlightPrefetch(int variantIdx, int segmentIdx) =>
      _inFlight.containsKey(_SegmentKey(variantIdx, segmentIdx));

  int get cachedAheadSegments {
    final segments = _variantSegments[_currentAnchorVariantIdx];
    if (segments == null) return 0;
    var count = 0;
    for (var idx = _currentAnchorSegIdx + 1; idx < segments.length; idx++) {
      if (!_cache.containsKey(_SegmentKey(_currentAnchorVariantIdx, idx))) {
        break;
      }
      count++;
    }
    return count;
  }

  double get cachedAheadSeconds {
    final segments = _variantSegments[_currentAnchorVariantIdx];
    if (segments == null) return 0.0;
    final durations = _variantSegmentDurations[_currentAnchorVariantIdx];
    var total = 0.0;
    for (var idx = _currentAnchorSegIdx + 1; idx < segments.length; idx++) {
      if (!_cache.containsKey(_SegmentKey(_currentAnchorVariantIdx, idx))) {
        break;
      }
      final dur = (durations != null && idx < durations.length)
          ? durations[idx]
          : 4.0;
      total += dur;
    }
    return total;
  }

  double segmentDurationSeconds(int variantIdx, int segmentIdx) {
    final durations = _variantSegmentDurations[variantIdx];
    if (durations == null || segmentIdx < 0 || segmentIdx >= durations.length) {
      return 4.0;
    }
    return durations[segmentIdx];
  }

  double segmentStartSeconds(int variantIdx, int segmentIdx) {
    final durations = _variantSegmentDurations[variantIdx];
    if (durations == null || segmentIdx <= 0) {
      return 0.0;
    }
    var total = 0.0;
    final limit = segmentIdx < durations.length ? segmentIdx : durations.length;
    for (var i = 0; i < limit; i++) {
      total += durations[i];
    }
    return total;
  }

  Future<void> waitForBufferCushion({
    int minSegments = 3,
    double minSeconds = 12.0,
    Duration maxWait = const Duration(seconds: 7),
  }) async {
    bool isSatisfied() {
      if (_disposed) return true;
      final segments = _variantSegments[_currentAnchorVariantIdx];
      if (segments == null) return false;
      final startIdx = _currentAnchorSegIdx + 1;
      final remaining = segments.length - startIdx;
      if (remaining <= 0) return true;

      final targetSegments = minSegments < remaining ? minSegments : remaining;
      final durations = _variantSegmentDurations[_currentAnchorVariantIdx];
      var remainingSeconds = 0.0;
      for (var idx = startIdx; idx < segments.length; idx++) {
        remainingSeconds += (durations != null && idx < durations.length)
            ? durations[idx]
            : 4.0;
      }
      final targetSeconds =
          minSeconds < remainingSeconds ? minSeconds : remainingSeconds;

      return cachedAheadSegments >= targetSegments &&
          cachedAheadSeconds >= targetSeconds - 0.001;
    }

    if (isSatisfied() || maxWait <= Duration.zero) return;

    final completer = Completer<void>();
    late final void Function() listener;
    listener = () {
      if (isSatisfied() && !completer.isCompleted) {
        completer.complete();
      }
    };
    _bufferListeners.add(listener);
    final timer = Timer(maxWait, () {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    try {
      await completer.future;
    } finally {
      timer.cancel();
      _bufferListeners.remove(listener);
    }
  }

  void _notifyBufferListeners() {
    if (_bufferListeners.isEmpty) return;
    for (final listener in List<void Function()>.from(_bufferListeners)) {
      try {
        listener();
      } catch (_) {}
    }
  }

  Future<Uri?> start({
    required Uri manifestUri,
    Map<String, String> headers = const {},
  }) async {
    await dispose();
    _disposed = false;
    _effectiveConcurrency = _maxAllowedConcurrency;
    _headers = Map<String, String>.from(headers);
    _httpClient = HttpClient()
      ..maxConnectionsPerHost = 10
      ..connectionTimeout = connectionTimeout
      ..idleTimeout = const Duration(seconds: 15);

    try {
      final bytes = await _fetchBytes(manifestUri, maxAttempts: maxFetchAttempts);
      if (bytes == null || _disposed) {
        await dispose();
        return null;
      }

      final body = utf8.decode(bytes, allowMalformed: true);
      if (!body.contains('#EXTM3U')) {
        await dispose();
        return null;
      }

      final isMaster = body.contains('#EXT-X-STREAM-INF');
      if (isMaster) {
        // If the master playlist declares separate audio tracks (#EXT-X-MEDIA:TYPE=AUDIO with URI),
        // let ExoPlayer play directly so we never lose audio.
        if (_hasSeparateAudioTrack(body)) {
          await dispose();
          return null;
        }
      }

      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      if (_disposed) {
        await dispose();
        return null;
      }

      _proxyBaseUrl = 'http://127.0.0.1:${_server!.port}';

      if (isMaster) {
        _rewrittenMasterPlaylist = _rewriteMasterPlaylist(
          body,
          manifestUri,
          _proxyBaseUrl,
        );
        if (_variantUris.isEmpty) {
          await dispose();
          return null;
        }
        _server!.listen(_handleRequest, onError: (_) {});
        return Uri.parse('$_proxyBaseUrl/master.m3u8');
      }

      // Direct media playlist (single variant v = 0)
      _variantUris.add(manifestUri);
      final rewritten = _rewriteMediaPlaylist(
        body,
        manifestUri,
        _proxyBaseUrl,
        variantIdx: 0,
      );
      if ((_variantSegments[0] ?? const []).isEmpty) {
        await dispose();
        return null;
      }
      _variantPlaylists[0] = rewritten;
      _server!.listen(_handleRequest, onError: (_) {});
      _prefetchUpcoming(0, -1);
      return Uri.parse('$_proxyBaseUrl/playlist.m3u8');
    } catch (_) {
      await dispose();
      return null;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    for (final entry in _inFlight.values.toList()) {
      entry.token.abort();
    }
    _inFlight.clear();
    _prefetchQueue.clear();
    _cache.clear();
    _cachedBytes = 0;
    _consecutiveFailures = 0;
    _consecutiveSuccesses = 0;
    _activeOnMissStreams = 0;
    _currentAnchorVariantIdx = 0;
    _currentAnchorSegIdx = -1;
    _effectiveConcurrency = _maxAllowedConcurrency;
    _variantUris.clear();
    _variantPlaylists.clear();
    _variantSegments.clear();
    _variantSegmentDurations.clear();
    _variantLoadsInFlight.clear();
    _notifyBufferListeners();
    _bufferListeners.clear();
    _rewrittenMasterPlaylist = '';
    _proxyBaseUrl = '';

    final server = _server;
    _server = null;
    final client = _httpClient;
    _httpClient = null;
    try {
      await server?.close(force: true);
    } catch (_) {}
    try {
      client?.close(force: true);
    } catch (_) {}
  }

  Future<void> _handleRequest(HttpRequest request) async {
    if (_disposed) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }

    try {
      final path = request.uri.path;
      if (path == '/master.m3u8') {
        if (_rewrittenMasterPlaylist.isEmpty) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        _writePlaylistResponse(request, _rewrittenMasterPlaylist);
        await request.response.close();
        return;
      }

      if (path == '/playlist.m3u8') {
        final playlist = _variantPlaylists[0];
        if (playlist == null || playlist.isEmpty) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        _writePlaylistResponse(request, playlist);
        await request.response.close();
        return;
      }

      if (path == '/variant') {
        final variantIdx = int.tryParse(request.uri.queryParameters['v'] ?? '');
        if (variantIdx == null ||
            variantIdx < 0 ||
            variantIdx >= _variantUris.length) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        final playlist = await _ensureVariantLoaded(variantIdx);
        if (_disposed) {
          request.response.statusCode = HttpStatus.serviceUnavailable;
          await request.response.close();
          return;
        }
        if (playlist == null) {
          request.response.statusCode = HttpStatus.badGateway;
          await request.response.close();
          return;
        }
        _writePlaylistResponse(request, playlist);
        await request.response.close();
        return;
      }

      final segPathMatch = RegExp(r'^/seg/(\d+)/(\d+)\.ts$').firstMatch(path);
      if (segPathMatch != null || path == '/seg') {
        final variantIdx = segPathMatch != null
            ? int.tryParse(segPathMatch.group(1)!)
            : (int.tryParse(request.uri.queryParameters['v'] ?? '') ?? 0);
        final segIdx = segPathMatch != null
            ? int.tryParse(segPathMatch.group(2)!)
            : int.tryParse(request.uri.queryParameters['i'] ?? '');
        final segments = variantIdx != null ? _variantSegments[variantIdx] : null;
        if (variantIdx == null ||
            segIdx == null ||
            segments == null ||
            segIdx < 0 ||
            segIdx >= segments.length) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        await _serveSegment(request, variantIdx, segIdx, segments[segIdx]);
        return;
      }

      if (path == '/raw') {
        final targetStr = request.uri.queryParameters['u'];
        final target = targetStr != null ? Uri.tryParse(targetStr) : null;
        if (target == null) {
          request.response.statusCode = HttpStatus.badRequest;
          await request.response.close();
          return;
        }
        final bytes = await _fetchBytes(target, maxAttempts: maxFetchAttempts);
        if (bytes == null) {
          request.response.statusCode = HttpStatus.badGateway;
          await request.response.close();
          return;
        }
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentLength = bytes.length;
        request.response.add(bytes);
        await request.response.close();
        return;
      }

      request.response.statusCode = HttpStatus.notFound;
      await request.response.close();
    } catch (_) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }

  void _writePlaylistResponse(HttpRequest request, String body) {
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/vnd.apple.mpegurl; charset=utf-8',
    );
    request.response.headers.set(
      HttpHeaders.cacheControlHeader,
      'no-store',
    );
    request.response.write(body);
  }

  Future<String?> _ensureVariantLoaded(
    int variantIdx, {
    bool prefetch = true,
  }) {
    final cached = _variantPlaylists[variantIdx];
    if (cached != null) return Future.value(cached);

    final existing = _variantLoadsInFlight[variantIdx];
    if (existing != null) return existing;

    final future = () async {
      final uri = _variantUris[variantIdx];
      final bytes = await _fetchBytes(uri, maxAttempts: maxFetchAttempts);
      if (bytes == null || _disposed) return null;
      final body = utf8.decode(bytes, allowMalformed: true);
      if (!body.contains('#EXTM3U')) return null;

      final rewritten = _rewriteMediaPlaylist(
        body,
        uri,
        _proxyBaseUrl,
        variantIdx: variantIdx,
      );
      if ((_variantSegments[variantIdx] ?? const []).isEmpty) return null;
      _variantPlaylists[variantIdx] = rewritten;
      if (prefetch) {
        _prefetchUpcoming(variantIdx, -1);
      }
      return rewritten;
    }();

    _variantLoadsInFlight[variantIdx] = future;
    future.whenComplete(() => _variantLoadsInFlight.remove(variantIdx));
    return future;
  }

  Future<void> _serveSegment(
    HttpRequest request,
    int variantIdx,
    int segIdx,
    Uri segmentUri,
  ) async {
    _abortStalePrefetches(variantIdx, segIdx);
    final minKeepBehind = keepBehindSegments < 0 ? 0 : keepBehindSegments;
    _evictOutsideWindow(variantIdx, segIdx - minKeepBehind);

    final key = _SegmentKey(variantIdx, segIdx);
    final _CachedSegment? segment = _touchCache(key);
    if (segment != null) {
      _prefetchUpcoming(variantIdx, segIdx);
    } else {
      final pending = _inFlight[key];
      if (pending != null) {
        pending.wasConsumed = true;
        _prefetchUpcoming(variantIdx, segIdx);
        final hasHeaders = await pending.headersReady.future;
        if (_disposed || pending.token.isAborted) {
          request.response.statusCode = HttpStatus.serviceUnavailable;
          await request.response.close();
          return;
        }
        if (hasHeaders) {
          await pending.pipeTo(request.response);
          return;
        }
        await _runOnMissStream(request, variantIdx, segIdx, segmentUri);
        return;
      } else {
        await _runOnMissStream(request, variantIdx, segIdx, segmentUri);
        return;
      }
    }

    if (_disposed) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }

    request.response.statusCode = HttpStatus.ok;
    request.response.headers.set(
      HttpHeaders.contentTypeHeader,
      segment.contentType,
    );
    request.response.headers.set(
      HttpHeaders.acceptRangesHeader,
      'none',
    );
    request.response.headers.contentLength = segment.bytes.length;
    request.response.add(segment.bytes);
    await request.response.close();
    try {
      onSegmentServed?.call(variantIdx, segIdx);
    } catch (_) {}
  }

  Future<void> _runOnMissStream(
    HttpRequest request,
    int variantIdx,
    int segIdx,
    Uri segmentUri,
  ) async {
    _activeOnMissStreams++;
    _prefetchUpcoming(variantIdx, segIdx);
    try {
      await _streamSegmentOnMiss(request, variantIdx, segIdx, segmentUri);
    } finally {
      _activeOnMissStreams--;
      if (_activeOnMissStreams < 0) _activeOnMissStreams = 0;
      _pumpPrefetchQueue();
    }
  }

  Future<void> _streamSegmentOnMiss(
    HttpRequest request,
    int variantIdx,
    int segIdx,
    Uri segmentUri,
  ) async {
    final primaryStreamed = await _tryStreamSingleUri(request, segmentUri);
    if (primaryStreamed || _disposed) {
      if (primaryStreamed && !_disposed) {
        try {
          onSegmentServed?.call(variantIdx, segIdx);
        } catch (_) {}
      }
      return;
    }

    // Primary segment failed (404 / hollow disguised PNG / upstream error).
    // Try aligned lower-quality variants before failing with 502.
    final fallback = await _fetchFromLowerVariants(
      variantIdx,
      segIdx,
      maxAttempts: maxFetchAttempts > 2 ? 2 : maxFetchAttempts,
    );
    if (fallback != null && !_disposed) {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.set(
        HttpHeaders.contentTypeHeader,
        fallback.contentType,
      );
      request.response.headers.set(HttpHeaders.acceptRangesHeader, 'none');
      request.response.headers.contentLength = fallback.bytes.length;
      request.response.add(fallback.bytes);
      try {
        await request.response.close();
      } catch (_) {}
      try {
        onSegmentServed?.call(variantIdx, segIdx);
      } catch (_) {}
      return;
    }

    if (!_disposed) {
      final startSec = segmentStartSeconds(variantIdx, segIdx);
      final durSec = segmentDurationSeconds(variantIdx, segIdx);
      try {
        onUnrecoverableSegment?.call(variantIdx, segIdx, startSec, durSec);
      } catch (_) {}
    }

    request.response.statusCode =
        _disposed ? HttpStatus.serviceUnavailable : HttpStatus.badGateway;
    try {
      await request.response.close();
    } catch (_) {}
  }

  Future<bool> _tryStreamSingleUri(
    HttpRequest request,
    Uri segmentUri,
  ) async {
    final attempts = maxFetchAttempts < 1 ? 1 : maxFetchAttempts;
    for (var attempt = 1; attempt <= attempts; attempt++) {
      final client = _httpClient;
      if (client == null || _disposed) {
        return false;
      }

      HttpClientRequest? upstreamReq;
      try {
        upstreamReq =
            await client.getUrl(segmentUri).timeout(connectionTimeout);
        if (_disposed) {
          upstreamReq.abort();
          return false;
        }
        _headers.forEach((key, value) {
          upstreamReq!.headers.set(key, value);
        });

        final upstreamRes =
            await upstreamReq.close().timeout(responseHeaderTimeout);
        if (upstreamRes.statusCode >= 200 && upstreamRes.statusCode < 300) {
          final rawMime =
              upstreamRes.headers.contentType?.mimeType.trim().toLowerCase() ??
                  '';
          final isHollowImageHeader = rawMime.startsWith('image/') &&
              upstreamRes.contentLength > 0 &&
              upstreamRes.contentLength < 188;
          if (isHollowImageHeader) {
            try {
              await upstreamRes.drain<void>();
            } catch (_) {}
            return false;
          }

          final contentType =
              _resolveSegmentContentType(upstreamRes.headers.contentType);
          final downstream = await _DirectSocketResponse.open(
            request.response,
            contentType: contentType,
            contentLength: upstreamRes.contentLength,
          );
          if (downstream == null) return true;

          final completer = Completer<void>();
          Timer? readTimeout;
          late final StreamSubscription<List<int>> sub;
          var receivedBytes = 0;
          var streamFailed = false;

          void finish({bool failed = false}) {
            if (failed) streamFailed = true;
            readTimeout?.cancel();
            if (!completer.isCompleted) {
              completer.complete();
            }
          }

          void resetTimeout() {
            readTimeout?.cancel();
            readTimeout = Timer(chunkStallTimeout, () {
              unawaited(sub.cancel());
              finish(failed: true);
            });
          }

          sub = upstreamRes.listen(
            (chunk) {
              if (_disposed) {
                unawaited(sub.cancel());
                finish(failed: true);
                return;
              }
              receivedBytes += chunk.length;
              if (!downstream.addChunk(chunk)) {
                unawaited(sub.cancel());
                finish(failed: true);
                return;
              }
              resetTimeout();
            },
            onDone: () => finish(
              failed: !_hasCompleteBody(upstreamRes, receivedBytes),
            ),
            onError: (_) => finish(failed: true),
            cancelOnError: true,
          );

          resetTimeout();
          await completer.future;
          if (streamFailed) {
            downstream.abort();
          } else {
            await downstream.closeCleanly();
          }
          return true;
        }

        final status = upstreamRes.statusCode;
        try {
          await upstreamRes.drain<void>();
        } catch (_) {}
        if (status == HttpStatus.notFound || status == HttpStatus.gone) {
          return false;
        }
      } catch (_) {
        try {
          upstreamReq?.abort();
        } catch (_) {}
      }

      if (_disposed || attempt >= attempts) {
        break;
      }

      final delayMs = retryBaseDelay.inMilliseconds * (1 << (attempt - 1));
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }

    return false;
  }

  void _abortStalePrefetches(int variantIdx, int activeSegIdx) {
    final minKeep = activeSegIdx;
    final maxKeep = activeSegIdx + prefetchAhead;
    _prefetchQueue.removeWhere(
      (k) =>
          k.variantIdx != variantIdx ||
          k.segmentIdx <= minKeep ||
          k.segmentIdx > maxKeep,
    );
    if (_inFlight.isEmpty) return;
    final staleKeys = _inFlight.keys.where((k) {
      if (k.variantIdx != variantIdx) return true;
      return k.segmentIdx < minKeep || k.segmentIdx > maxKeep;
    }).toList();

    for (final k in staleKeys) {
      final entry = _inFlight.remove(k);
      entry?.token.abort();
    }
  }

  void _prefetchUpcoming(int variantIdx, int currentIdx) {
    if (_disposed || prefetchAhead <= 0) return;
    final segments = _variantSegments[variantIdx];
    if (segments == null) return;

    _currentAnchorVariantIdx = variantIdx;
    _currentAnchorSegIdx = currentIdx;
    _prefetchQueue.clear();

    for (var step = 1; step <= prefetchAhead; step++) {
      final targetIdx = currentIdx + step;
      if (targetIdx < 0 || targetIdx >= segments.length) break;
      final key = _SegmentKey(variantIdx, targetIdx);
      if (_cache.containsKey(key) || _inFlight.containsKey(key)) {
        continue;
      }
      _prefetchQueue.add(key);
    }

    _pumpPrefetchQueue();
  }

  void _pumpPrefetchQueue() {
    if (_disposed || prefetchAhead <= 0 || _prefetchQueue.isEmpty) return;
    if (_activeOnMissStreams > 0) return;

    final immediateKey =
        _SegmentKey(_currentAnchorVariantIdx, _currentAnchorSegIdx + 1);
    final isImmediateCached = _cache.containsKey(immediateKey);
    var allowedSlots = _effectiveConcurrency;
    if (!isImmediateCached && allowedSlots > 2) {
      allowedSlots = 2;
    }

    while (_inFlight.length < allowedSlots && _prefetchQueue.isNotEmpty) {
      final key = _prefetchQueue.first;
      if (maxCacheBytes > 0 &&
          _cachedBytes >= (maxCacheBytes * 85) ~/ 100 &&
          key.segmentIdx > _currentAnchorSegIdx + 2) {
        break;
      }
      _prefetchQueue.removeAt(0);
      final segments = _variantSegments[key.variantIdx];
      if (segments == null ||
          key.segmentIdx < 0 ||
          key.segmentIdx >= segments.length) {
        continue;
      }
      if (_cache.containsKey(key) || _inFlight.containsKey(key)) {
        continue;
      }

      final token = _PrefetchToken();
      final inFlight = _InFlightPrefetch(token: token);
      _inFlight[key] = inFlight;
      unawaited(
        _fetchSegmentWithVariantFallback(
          key.variantIdx,
          key.segmentIdx,
          segments[key.segmentIdx],
          maxAttempts: maxFetchAttempts > 2 ? 2 : maxFetchAttempts,
          token: token,
          inFlight: inFlight,
        ).then((data) {
          final current = _inFlight[key];
          if (identical(current?.token, token)) {
            _inFlight.remove(key);
          }
          if (!_disposed && !token.isAborted && data != null) {
            _recordPrefetchSuccess();
            inFlight.finishSuccess(data);
            _storeInCache(key, data);
          } else {
            if (!_disposed && !token.isAborted) {
              _recordPrefetchFailure();
            }
            inFlight.finishFailure();
          }
          _pumpPrefetchQueue();
        }),
      );
    }
  }

  void _recordPrefetchSuccess() {
    _consecutiveFailures = 0;
    _consecutiveSuccesses++;
    if (_consecutiveSuccesses >= 2 &&
        _effectiveConcurrency < _maxAllowedConcurrency) {
      _effectiveConcurrency++;
      _consecutiveSuccesses = 0;
    }
  }

  void _recordPrefetchFailure() {
    _consecutiveSuccesses = 0;
    _consecutiveFailures++;
    if (_consecutiveFailures >= 1 && _effectiveConcurrency > 1) {
      _effectiveConcurrency--;
    }
  }

  _CachedSegment? _touchCache(_SegmentKey key) {
    final existing = _cache.remove(key);
    if (existing != null) {
      _cache[key] = existing;
    }
    return existing;
  }

  void _storeInCache(_SegmentKey key, _CachedSegment segment) {
    if (maxCacheBytes > 0 && segment.bytes.length > maxCacheBytes) {
      return;
    }
    _removeFromCache(key);

    if (maxCacheBytes > 0 && _cachedBytes + segment.bytes.length > maxCacheBytes) {
      // Only evict strictly lower-priority entries so distant segments never evict N+1.
      while (_cache.isNotEmpty &&
          _cachedBytes + segment.bytes.length > maxCacheBytes) {
        final victim = _pickEvictionVictim(incomingKey: key);
        if (victim == null) {
          return;
        }
        _removeFromCache(victim);
      }
    }

    _cache[key] = segment;
    _cachedBytes += segment.bytes.length;
    _pruneCache();
    _notifyBufferListeners();
  }

  _SegmentKey? _pickEvictionVictim({_SegmentKey? incomingKey}) {
    if (_cache.isEmpty) return null;

    // 1. Prefer evicting segments from other variants.
    for (final k in _cache.keys) {
      if (k.variantIdx != _currentAnchorVariantIdx) return k;
    }

    // 2. Next evict segments behind or at the current anchor (oldest first).
    _SegmentKey? oldestBehind;
    for (final k in _cache.keys) {
      if (k.segmentIdx <= _currentAnchorSegIdx) {
        if (oldestBehind == null || k.segmentIdx < oldestBehind.segmentIdx) {
          oldestBehind = k;
        }
      }
    }
    if (oldestBehind != null) return oldestBehind;

    // 3. Finally evict the segment furthest ahead of the anchor.
    _SegmentKey? furthestAhead;
    for (final k in _cache.keys) {
      if (furthestAhead == null || k.segmentIdx > furthestAhead.segmentIdx) {
        furthestAhead = k;
      }
    }
    if (furthestAhead != null &&
        incomingKey != null &&
        incomingKey.variantIdx == _currentAnchorVariantIdx &&
        incomingKey.segmentIdx > _currentAnchorSegIdx &&
        furthestAhead.segmentIdx <= incomingKey.segmentIdx) {
      // Do not evict a closer segment to make room for a further-ahead segment.
      return null;
    }
    return furthestAhead;
  }

  _CachedSegment? _removeFromCache(_SegmentKey key) {
    final removed = _cache.remove(key);
    if (removed != null) {
      _cachedBytes -= removed.bytes.length;
      if (_cachedBytes < 0) _cachedBytes = 0;
    }
    return removed;
  }

  void _evictOutsideWindow(int variantIdx, int minKeepIdx) {
    if (_cache.isEmpty) return;
    final toRemove = _cache.keys
        .where((k) => k.variantIdx != variantIdx || k.segmentIdx < minKeepIdx)
        .toList();
    for (final k in toRemove) {
      _removeFromCache(k);
    }
  }

  void _pruneCache() {
    while (_cache.isNotEmpty &&
        (_cache.length > maxCachedSegments ||
            (maxCacheBytes > 0 && _cachedBytes > maxCacheBytes))) {
      final victim = _pickEvictionVictim();
      if (victim == null) break;
      _removeFromCache(victim);
    }
  }

  static Uri? pickBestVariantUri(
    String masterPlaylist,
    Uri baseUri, {
    bool preferMaxQuality = true,
  }) {
    final variants = _parseMasterVariants(masterPlaylist, baseUri);
    if (variants.isEmpty) return null;
    if (!preferMaxQuality) return variants.first.uri;
    variants.sort(_compareVariantsDesc);
    return variants.first.uri;
  }

  static int _compareVariantsDesc(_MasterVariant a, _MasterVariant b) {
    final h = b.height.compareTo(a.height);
    if (h != 0) return h;
    final bw = b.bandwidth.compareTo(a.bandwidth);
    if (bw != 0) return bw;
    return a.originalIndex.compareTo(b.originalIndex);
  }

  static List<_MasterVariant> _parseMasterVariants(
    String masterPlaylist,
    Uri baseUri,
  ) {
    final lines = const LineSplitter().convert(masterPlaylist);
    final variants = <_MasterVariant>[];

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (!line.startsWith('#EXT-X-STREAM-INF:')) continue;

      String? nextUrlLine;
      for (var j = i + 1; j < lines.length; j++) {
        final candidate = lines[j].trim();
        if (candidate.isEmpty) continue;
        if (candidate.startsWith('#')) continue;
        nextUrlLine = candidate;
        i = j;
        break;
      }
      if (nextUrlLine == null) continue;

      final resolved = baseUri.resolve(nextUrlLine);
      final resMatch = RegExp(r'RESOLUTION=(\d+)x(\d+)').firstMatch(line);
      final bwMatch = RegExp(r'BANDWIDTH=(\d+)').firstMatch(line);
      final height = int.tryParse(resMatch?.group(2) ?? '') ?? 0;
      final bandwidth = int.tryParse(bwMatch?.group(1) ?? '') ?? 0;

      variants.add(
        _MasterVariant(
          infLine: line,
          uri: resolved,
          height: height,
          bandwidth: bandwidth,
          originalIndex: variants.length,
        ),
      );
    }

    return variants;
  }

  static bool _hasSeparateAudioTrack(String masterPlaylist) {
    final uriPattern = RegExp(r'URI="[^"]+"', caseSensitive: false);
    final typeAudioPattern = RegExp(r'TYPE=AUDIO\b', caseSensitive: false);
    for (final rawLine in const LineSplitter().convert(masterPlaylist)) {
      final line = rawLine.trim();
      if (line.toUpperCase().startsWith('#EXT-X-MEDIA:') &&
          typeAudioPattern.hasMatch(line) &&
          uriPattern.hasMatch(line)) {
        return true;
      }
    }
    return false;
  }

  String _rewriteMasterPlaylist(
    String body,
    Uri baseUri,
    String proxyBase,
  ) {
    _variantUris.clear();
    final lines = const LineSplitter().convert(body);
    final headerLines = <String>[];
    final variants = _parseMasterVariants(body, baseUri);
    final uriAttrPattern = RegExp(r'URI="([^"]+)"');

    if (preferMaxQuality) {
      variants.sort(_compareVariantsDesc);
    }

    // Preserve global master tags (excluding variant entries which we emit sorted below)
    var skipNextUri = false;
    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.startsWith('#EXT-X-STREAM-INF:')) {
        skipNextUri = true;
        continue;
      }
      if (skipNextUri && !line.startsWith('#')) {
        skipNextUri = false;
        continue;
      }
      if (line.startsWith('#')) {
        if (line.startsWith('#EXT-X-I-FRAME-STREAM-INF:')) {
          continue;
        }
        if (line.startsWith('#EXT-X-MEDIA:') && uriAttrPattern.hasMatch(line)) {
          final rewritten = line.replaceAllMapped(uriAttrPattern, (m) {
            final abs = baseUri.resolve(m.group(1)!).toString();
            final proxied =
                '$proxyBase/raw?u=${Uri.encodeQueryComponent(abs)}';
            return 'URI="$proxied"';
          });
          headerLines.add(rewritten);
        } else {
          headerLines.add(line);
        }
      }
    }

    final out = StringBuffer();
    if (headerLines.isEmpty || headerLines.first != '#EXTM3U') {
      out.writeln('#EXTM3U');
    }
    for (final h in headerLines) {
      out.writeln(h);
    }

    for (var idx = 0; idx < variants.length; idx++) {
      final variant = variants[idx];
      _variantUris.add(variant.uri);
      out.writeln(variant.infLine);
      out.writeln('$proxyBase/variant?v=$idx');
    }

    return out.toString();
  }

  String _rewriteMediaPlaylist(
    String body,
    Uri baseUri,
    String proxyBase, {
    required int variantIdx,
  }) {
    final segments = <Uri>[];
    final durations = <double>[];
    final lines = const LineSplitter().convert(body);
    final out = StringBuffer();
    final uriAttrPattern = RegExp(r'URI="([^"]+)"');
    final extInfPattern = RegExp(r'^#EXTINF:([0-9]+(?:\.[0-9]+)?)');
    double? pendingDuration;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        out.writeln();
        continue;
      }
      if (line.startsWith('#')) {
        final extInfMatch = extInfPattern.firstMatch(line);
        if (extInfMatch != null) {
          final parsed = double.tryParse(extInfMatch.group(1)!);
          if (parsed != null && parsed.isFinite && parsed > 0) {
            pendingDuration = parsed;
          }
        }
        if ((line.startsWith('#EXT-X-KEY:') || line.startsWith('#EXT-X-MAP:')) &&
            uriAttrPattern.hasMatch(line)) {
          final rewritten = line.replaceAllMapped(uriAttrPattern, (m) {
            final abs = baseUri.resolve(m.group(1)!).toString();
            final proxied =
                '$proxyBase/raw?u=${Uri.encodeQueryComponent(abs)}';
            return 'URI="$proxied"';
          });
          out.writeln(rewritten);
        } else {
          out.writeln(line);
        }
        continue;
      }

      final segmentUri = baseUri.resolve(line);
      final idx = segments.length;
      segments.add(segmentUri);
      durations.add(pendingDuration ?? 4.0);
      pendingDuration = null;
      out.writeln('$proxyBase/seg/$variantIdx/$idx.ts');
    }

    _variantSegments[variantIdx] = segments;
    _variantSegmentDurations[variantIdx] = durations;
    return out.toString();
  }

  static String _resolveSegmentContentType(ContentType? upstream) {
    final mime = upstream?.mimeType.trim().toLowerCase() ?? '';
    if (mime.isEmpty ||
        mime == 'application/octet-stream' ||
        mime == 'binary/octet-stream' ||
        mime == 'text/plain' ||
        mime.startsWith('image/')) {
      return 'video/mp2t';
    }
    return mime;
  }

  Future<_CachedSegment?> _fetchSegmentWithVariantFallback(
    int variantIdx,
    int segIdx,
    Uri primaryUri, {
    int maxAttempts = 2,
    _PrefetchToken? token,
    _InFlightPrefetch? inFlight,
  }) async {
    final primary = await _fetchResource(
      primaryUri,
      maxAttempts: maxAttempts,
      token: token,
      inFlight: inFlight,
      validateDisguisedImage: true,
    );
    if (primary != null) return primary;
    if (_disposed || (token?.isAborted ?? false)) return null;
    if (inFlight != null && inFlight.wasConsumed) return null;

    return _fetchFromLowerVariants(
      variantIdx,
      segIdx,
      maxAttempts: maxAttempts,
      token: token,
      inFlight: inFlight,
    );
  }

  Future<_CachedSegment?> _fetchFromLowerVariants(
    int variantIdx,
    int segIdx, {
    int maxAttempts = 2,
    _PrefetchToken? token,
    _InFlightPrefetch? inFlight,
  }) async {
    final primarySegments = _variantSegments[variantIdx];
    if (primarySegments == null) return null;

    for (var altIdx = variantIdx + 1; altIdx < _variantUris.length; altIdx++) {
      if (_disposed || (token?.isAborted ?? false)) return null;
      await _ensureVariantLoaded(altIdx, prefetch: false);
      if (_disposed || (token?.isAborted ?? false)) return null;

      final altSegments = _variantSegments[altIdx];
      if (altSegments == null ||
          altSegments.length != primarySegments.length ||
          segIdx < 0 ||
          segIdx >= altSegments.length) {
        continue;
      }

      inFlight?.resetForRetry();
      final candidate = await _fetchResource(
        altSegments[segIdx],
        maxAttempts: maxAttempts,
        token: token,
        inFlight: inFlight,
        validateDisguisedImage: true,
      );
      if (candidate != null) return candidate;
      if (inFlight != null && inFlight.wasConsumed) return null;
    }

    return null;
  }

  Future<Uint8List?> _fetchBytes(
    Uri uri, {
    int maxAttempts = 4,
    _PrefetchToken? token,
  }) async {
    final resource = await _fetchResource(
      uri,
      maxAttempts: maxAttempts,
      token: token,
    );
    return resource?.bytes;
  }

  Future<_CachedSegment?> _fetchResource(
    Uri uri, {
    int maxAttempts = 4,
    _PrefetchToken? token,
    _InFlightPrefetch? inFlight,
    bool validateDisguisedImage = false,
  }) async {
    final attempts = maxAttempts < 1 ? 1 : maxAttempts;
    for (var attempt = 1; attempt <= attempts; attempt++) {
      final client = _httpClient;
      if (client == null || _disposed || (token?.isAborted ?? false)) {
        return null;
      }

      HttpClientRequest? req;
      try {
        req = await client.getUrl(uri).timeout(connectionTimeout);
        if (_disposed || (token?.isAborted ?? false)) {
          req.abort();
          return null;
        }
        token?.attach(req);

        _headers.forEach((key, value) {
          req!.headers.set(key, value);
        });

        final res = await req.close().timeout(responseHeaderTimeout);
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final rawMime =
              res.headers.contentType?.mimeType.trim().toLowerCase() ?? '';
          if (validateDisguisedImage &&
              rawMime.startsWith('image/') &&
              res.contentLength > 0 &&
              res.contentLength < 188) {
            try {
              await res.drain<void>();
            } catch (_) {}
            token?.detach(req);
            return null;
          }

          final contentType = _resolveSegmentContentType(res.headers.contentType);
          final shouldDeferInFlightPipe =
              validateDisguisedImage && rawMime.startsWith('image/');
          if (!shouldDeferInFlightPipe) {
            inFlight?.onHeaders(contentType, res.contentLength);
          }
          final data = await _readResponseBytes(
            res,
            token: token,
            onChunk: shouldDeferInFlightPipe ? null : inFlight?.addChunk,
          );
          token?.detach(req);
          if (data != null) {
            if (validateDisguisedImage) {
              final normalized = _normalizeSegmentBytes(data);
              if (normalized == null) {
                return null;
              }
              if (shouldDeferInFlightPipe && inFlight != null) {
                inFlight.onHeaders(contentType, normalized.length);
                inFlight.addChunk(normalized);
              }
              return _CachedSegment(
                bytes: normalized,
                contentType: contentType,
              );
            }
            return _CachedSegment(bytes: data, contentType: contentType);
          }
          try {
            req.abort();
          } catch (_) {}
          if (_disposed || (token?.isAborted ?? false)) return null;
          // If an active consumer already started reading partial chunks, do not retry.
          if (inFlight != null) {
            if (inFlight.wasConsumed) {
              return null;
            }
            inFlight.resetForRetry();
          }
        } else {
          final status = res.statusCode;
          try {
            await res.drain<void>();
          } catch (_) {}
          token?.detach(req);

          // Permanent missing-resource status codes: fail fast without retrying.
          if (status == HttpStatus.notFound || status == HttpStatus.gone) {
            return null;
          }
        }
      } catch (_) {
        try {
          req?.abort();
        } catch (_) {}
        token?.detach(req);
      }

      if (_disposed || (token?.isAborted ?? false) || attempt >= attempts) {
        return null;
      }

      final delayMs = retryBaseDelay.inMilliseconds * (1 << (attempt - 1));
      await Future<void>.delayed(Duration(milliseconds: delayMs));
    }
    return null;
  }

  Future<Uint8List?> _readResponseBytes(
    HttpClientResponse res, {
    _PrefetchToken? token,
    void Function(List<int> chunk)? onChunk,
  }) {
    if (_disposed || (token?.isAborted ?? false)) {
      return Future.value(null);
    }
    final completer = Completer<Uint8List?>();
    final builder = BytesBuilder(copy: false);
    Timer? readTimeout;

    void finish(Uint8List? value) {
      readTimeout?.cancel();
      if (!completer.isCompleted) {
        completer.complete(value);
      }
    }

    late final StreamSubscription<List<int>> sub;

    void resetTimeout() {
      readTimeout?.cancel();
      readTimeout = Timer(chunkStallTimeout, () {
        unawaited(sub.cancel());
        finish(null);
      });
    }

    sub = res.listen(
      (chunk) {
        if (_disposed || (token?.isAborted ?? false)) {
          unawaited(sub.cancel());
          finish(null);
          return;
        }
        builder.add(chunk);
        onChunk?.call(chunk);
        resetTimeout();
      },
      onDone: () {
        if (_disposed || (token?.isAborted ?? false)) {
          finish(null);
          return;
        }
        final bytes = builder.takeBytes();
        finish(_hasCompleteBody(res, bytes.length) ? bytes : null);
      },
      onError: (_) => finish(null),
      cancelOnError: true,
    );

    resetTimeout();
    token?.attachCancel(() {
      readTimeout?.cancel();
      unawaited(sub.cancel());
      finish(null);
    });

    return completer.future;
  }
}

class _MasterVariant {
  const _MasterVariant({
    required this.infLine,
    required this.uri,
    required this.height,
    required this.bandwidth,
    required this.originalIndex,
  });

  final String infLine;
  final Uri uri;
  final int height;
  final int bandwidth;
  final int originalIndex;
}

class _SegmentKey {
  const _SegmentKey(this.variantIdx, this.segmentIdx);

  final int variantIdx;
  final int segmentIdx;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _SegmentKey &&
          other.variantIdx == variantIdx &&
          other.segmentIdx == segmentIdx;

  @override
  int get hashCode => Object.hash(variantIdx, segmentIdx);
}

class _PrefetchToken {
  bool _aborted = false;
  HttpClientRequest? _request;
  void Function()? _onCancel;

  bool get isAborted => _aborted;

  void attach(HttpClientRequest request) {
    if (_aborted) {
      try {
        request.abort();
      } catch (_) {}
      return;
    }
    _request = request;
  }

  void attachCancel(void Function() onCancel) {
    if (_aborted) {
      onCancel();
      return;
    }
    _onCancel = onCancel;
  }

  void detach(HttpClientRequest? request) {
    if (identical(_request, request)) {
      _request = null;
    }
    _onCancel = null;
  }

  void abort() {
    _aborted = true;
    final cancel = _onCancel;
    _onCancel = null;
    if (cancel != null) {
      try {
        cancel();
      } catch (_) {}
    }
    final req = _request;
    _request = null;
    if (req != null) {
      try {
        req.abort();
      } catch (_) {}
    }
  }
}

class _CachedSegment {
  const _CachedSegment({
    required this.bytes,
    required this.contentType,
  });

  final Uint8List bytes;
  final String contentType;
}

class _InFlightPrefetch {
  _InFlightPrefetch({required this.token});

  final _PrefetchToken token;
  Completer<bool> headersReady = Completer<bool>();
  bool wasConsumed = false;

  String _contentType = 'video/mp2t';
  int _contentLength = -1;
  final List<List<int>> _chunks = [];
  bool _done = false;
  bool _failed = false;
  void Function(List<int> chunk)? _onChunk;
  void Function()? _onFinish;

  void resetForRetry() {
    if (wasConsumed) return;
    _chunks.clear();
    _contentLength = -1;
    _done = false;
    _failed = false;
    if (headersReady.isCompleted) {
      headersReady = Completer<bool>();
    }
  }

  void onHeaders(String contentType, int contentLength) {
    _contentType = contentType;
    _contentLength = contentLength;
    if (!headersReady.isCompleted) {
      headersReady.complete(true);
    }
  }

  void addChunk(List<int> chunk) {
    _chunks.add(chunk);
    _onChunk?.call(chunk);
  }

  void finishSuccess(_CachedSegment segment) {
    _done = true;
    if (!headersReady.isCompleted) {
      headersReady.complete(true);
    }
    _onFinish?.call();
    _onChunk = null;
    _onFinish = null;
  }

  void finishFailure() {
    _done = true;
    _failed = true;
    if (!headersReady.isCompleted) {
      headersReady.complete(false);
    }
    _onFinish?.call();
    _onChunk = null;
    _onFinish = null;
  }

  Future<void> pipeTo(HttpResponse response) async {
    final downstream = await _DirectSocketResponse.open(
      response,
      contentType: _contentType,
      contentLength: _contentLength,
    );
    if (downstream == null) return;

    for (final chunk in List<List<int>>.from(_chunks)) {
      if (!downstream.addChunk(chunk)) {
        downstream.abort();
        return;
      }
    }

    if (_done) {
      if (_failed) {
        downstream.abort();
      } else {
        await downstream.closeCleanly();
      }
      return;
    }

    final doneCompleter = Completer<void>();
    _onChunk = (chunk) {
      if (!downstream.addChunk(chunk)) {
        _onChunk = null;
        downstream.abort();
        if (!doneCompleter.isCompleted) doneCompleter.complete();
      }
    };
    _onFinish = () {
      if (!doneCompleter.isCompleted) doneCompleter.complete();
    };

    await doneCompleter.future;
    if (_failed) {
      downstream.abort();
    } else {
      await downstream.closeCleanly();
    }
  }
}

class _DirectSocketResponse {
  _DirectSocketResponse._(this._socket, this._chunked);

  final Socket _socket;
  final bool _chunked;
  bool _closed = false;

  static Future<_DirectSocketResponse?> open(
    HttpResponse response, {
    required String contentType,
    required int contentLength,
  }) async {
    try {
      final socket = await response.detachSocket(writeHeaders: false);
      final chunked = contentLength < 0;
      final headerBuf = StringBuffer()
        ..write('HTTP/1.1 200 OK\r\n')
        ..write('Content-Type: $contentType\r\n')
        ..write('Accept-Ranges: none\r\n')
        ..write('Cache-Control: no-store\r\n');
      if (chunked) {
        headerBuf.write('Transfer-Encoding: chunked\r\n');
      } else {
        headerBuf.write('Content-Length: $contentLength\r\n');
      }
      headerBuf.write('Connection: close\r\n\r\n');
      socket.add(ascii.encode(headerBuf.toString()));
      return _DirectSocketResponse._(socket, chunked);
    } catch (_) {
      return null;
    }
  }

  bool addChunk(List<int> chunk) {
    if (_closed) return false;
    if (chunk.isEmpty) return true;
    try {
      if (_chunked) {
        _socket.add(ascii.encode('${chunk.length.toRadixString(16)}\r\n'));
        _socket.add(chunk);
        _socket.add(const <int>[13, 10]);
      } else {
        _socket.add(chunk);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> closeCleanly() async {
    if (_closed) return;
    _closed = true;
    try {
      if (_chunked) {
        _socket.add(const <int>[48, 13, 10, 13, 10]);
      }
      await _socket.flush();
      await _socket.close();
    } catch (_) {
      _socket.destroy();
    }
  }

  void abort() {
    if (_closed) return;
    _closed = true;
    _socket.destroy();
  }
}

bool _hasImageHeader(Uint8List bytes) {
  if (bytes.length >= 8 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47 &&
      bytes[4] == 0x0D &&
      bytes[5] == 0x0A &&
      bytes[6] == 0x1A &&
      bytes[7] == 0x0A) {
    return true;
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0xFF &&
      bytes[1] == 0xD8 &&
      bytes[2] == 0xFF) {
    return true;
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x47 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x38) {
    return true;
  }
  return false;
}

int _findMpegTsSyncOffset(Uint8List bytes) {
  const packetSize = 188;
  if (bytes.length < packetSize * 3) return -1;
  final maxScan = bytes.length - packetSize * 2;
  final limit = maxScan < 4096 ? maxScan : 4096;
  for (var i = 0; i < limit; i++) {
    if (bytes[i] == 0x47 &&
        bytes[i + packetSize] == 0x47 &&
        bytes[i + packetSize * 2] == 0x47) {
      return i;
    }
  }
  return -1;
}

Uint8List? _normalizeSegmentBytes(Uint8List bytes) {
  if (!_hasImageHeader(bytes)) return bytes;
  final tsOffset = _findMpegTsSyncOffset(bytes);
  if (tsOffset < 0) return null;
  if (tsOffset == 0) return bytes;
  return Uint8List.sublistView(bytes, tsOffset);
}

bool _hasCompleteBody(HttpClientResponse res, int receivedBytes) {
  if (receivedBytes <= 0) return false;
  final encoding = res.headers.value(HttpHeaders.contentEncodingHeader)?.trim().toLowerCase();
  if (encoding != null && encoding.isNotEmpty && encoding != 'identity') {
    return true;
  }
  if (res.contentLength > 0 && receivedBytes != res.contentLength) {
    return false;
  }
  return true;
}
