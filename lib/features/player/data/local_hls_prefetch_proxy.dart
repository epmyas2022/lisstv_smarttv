import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class LocalHlsPrefetchProxy {
  LocalHlsPrefetchProxy({
    this.preferMaxQuality = true,
    this.prefetchAhead = 3,
    this.maxCachedSegments = 10,
  });

  final bool preferMaxQuality;
  final int prefetchAhead;
  final int maxCachedSegments;

  HttpServer? _server;
  HttpClient? _httpClient;
  Map<String, String> _headers = const {};
  String _rewrittenMediaPlaylist = '';
  final List<Uri> _segments = [];
  final LinkedHashMap<int, Uint8List> _cache = LinkedHashMap<int, Uint8List>();
  final Map<int, Future<Uint8List?>> _inFlight = {};
  bool _disposed = false;

  int get port => _server?.port ?? 0;

  Future<Uri?> start({
    required Uri manifestUri,
    Map<String, String> headers = const {},
  }) async {
    await dispose();
    _disposed = false;
    _headers = Map<String, String>.from(headers);
    _httpClient = HttpClient()
      ..maxConnectionsPerHost = 6
      ..connectionTimeout = const Duration(seconds: 12)
      ..idleTimeout = const Duration(seconds: 15);

    try {
      final resolved = await _resolveToMediaPlaylist(manifestUri);
      if (resolved == null || _disposed) {
        await dispose();
        return null;
      }

      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      if (_disposed) {
        await dispose();
        return null;
      }

      final baseUrl = 'http://127.0.0.1:${_server!.port}';
      _rewrittenMediaPlaylist = _rewriteMediaPlaylist(
        resolved.body,
        resolved.uri,
        baseUrl,
      );

      if (_segments.isEmpty) {
        await dispose();
        return null;
      }

      _server!.listen(_handleRequest, onError: (_) {});

      // Pre-warm the first few segments immediately so playback starts fast.
      _prefetchUpcoming(-1);

      return Uri.parse('$baseUrl/playlist.m3u8');
    } catch (_) {
      await dispose();
      return null;
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    final server = _server;
    _server = null;
    final client = _httpClient;
    _httpClient = null;
    _cache.clear();
    _inFlight.clear();
    _segments.clear();
    _rewrittenMediaPlaylist = '';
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
      if (path == '/playlist.m3u8') {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/vnd.apple.mpegurl; charset=utf-8',
        );
        request.response.headers.set(
          HttpHeaders.cacheControlHeader,
          'no-store',
        );
        request.response.write(_rewrittenMediaPlaylist);
        await request.response.close();
        return;
      }

      if (path == '/seg') {
        final idx = int.tryParse(request.uri.queryParameters['i'] ?? '');
        if (idx == null || idx < 0 || idx >= _segments.length) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
          return;
        }
        await _serveSegment(request, idx);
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
        final bytes = await _fetchBytes(target);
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

  Future<void> _serveSegment(HttpRequest request, int idx) async {
    _evictBehind(idx - 1);
    _prefetchUpcoming(idx);

    Uint8List? bytes = _cache.remove(idx);
    if (bytes == null) {
      final pending = _inFlight[idx];
      if (pending != null) {
        bytes = await pending;
        _cache.remove(idx);
      }
    }
    bytes ??= await _fetchBytes(_segments[idx]);

    if (_disposed) {
      request.response.statusCode = HttpStatus.serviceUnavailable;
      await request.response.close();
      return;
    }

    if (bytes == null) {
      request.response.statusCode = HttpStatus.badGateway;
      await request.response.close();
      return;
    }

    request.response.statusCode = HttpStatus.ok;
    request.response.headers.set(
      HttpHeaders.contentTypeHeader,
      'video/mp2t',
    );
    request.response.headers.contentLength = bytes.length;
    request.response.add(bytes);
    await request.response.close();
  }

  void _prefetchUpcoming(int currentIdx) {
    if (_disposed) return;
    for (var step = 1; step <= prefetchAhead; step++) {
      final targetIdx = currentIdx + step;
      if (targetIdx < 0 || targetIdx >= _segments.length) break;
      if (_cache.containsKey(targetIdx) || _inFlight.containsKey(targetIdx)) {
        continue;
      }
      final future = _fetchBytes(_segments[targetIdx]).then((data) {
        _inFlight.remove(targetIdx);
        if (!_disposed && data != null) {
          _cache[targetIdx] = data;
          _pruneCache();
        }
        return data;
      });
      _inFlight[targetIdx] = future;
    }
  }

  void _evictBehind(int minKeepIdx) {
    if (minKeepIdx <= 0 || _cache.isEmpty) return;
    final toRemove = _cache.keys.where((k) => k < minKeepIdx).toList();
    for (final k in toRemove) {
      _cache.remove(k);
    }
  }

  void _pruneCache() {
    while (_cache.length > maxCachedSegments) {
      _cache.remove(_cache.keys.first);
    }
  }

  Future<_FetchedPlaylist?> _resolveToMediaPlaylist(
    Uri uri, {
    int depth = 0,
  }) async {
    if (depth > 3 || _disposed) return null;
    final bytes = await _fetchBytes(uri);
    if (bytes == null || _disposed) return null;
    final body = utf8.decode(bytes, allowMalformed: true);
    if (!body.contains('#EXTM3U')) return null;

    if (!body.contains('#EXT-X-STREAM-INF')) {
      return _FetchedPlaylist(uri: uri, body: body);
    }

    // If the master playlist declares separate audio tracks (#EXT-X-MEDIA:TYPE=AUDIO with URI),
    // skip collapsing to a single variant so we never lose audio.
    if (RegExp(r'#EXT-X-MEDIA:.*TYPE=AUDIO.*URI="', caseSensitive: false)
        .hasMatch(body)) {
      return null;
    }

    final bestVariant = pickBestVariantUri(
      body,
      uri,
      preferMaxQuality: preferMaxQuality,
    );
    if (bestVariant == null) return null;
    return _resolveToMediaPlaylist(bestVariant, depth: depth + 1);
  }

  static Uri? pickBestVariantUri(
    String masterPlaylist,
    Uri baseUri, {
    bool preferMaxQuality = true,
  }) {
    final lines = const LineSplitter().convert(masterPlaylist);
    Uri? selectedUri;
    var bestHeight = -1;
    var bestBandwidth = -1;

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

      if (!preferMaxQuality) {
        return resolved;
      }

      final isBetter = selectedUri == null ||
          height > bestHeight ||
          (height == bestHeight && bandwidth > bestBandwidth);
      if (isBetter) {
        selectedUri = resolved;
        bestHeight = height;
        bestBandwidth = bandwidth;
      }
    }

    return selectedUri;
  }

  String _rewriteMediaPlaylist(String body, Uri baseUri, String proxyBase) {
    _segments.clear();
    final lines = const LineSplitter().convert(body);
    final out = StringBuffer();
    final uriAttrPattern = RegExp(r'URI="([^"]+)"');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        out.writeln();
        continue;
      }
      if (line.startsWith('#')) {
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
      final idx = _segments.length;
      _segments.add(segmentUri);
      out.writeln('$proxyBase/seg?i=$idx');
    }

    return out.toString();
  }

  Future<Uint8List?> _fetchBytes(Uri uri) async {
    final client = _httpClient;
    if (client == null || _disposed) return null;
    try {
      final req = await client.getUrl(uri);
      _headers.forEach((key, value) {
        req.headers.set(key, value);
      });
      final res = await req.close();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in res) {
        if (_disposed) return null;
        builder.add(chunk);
      }
      return builder.takeBytes();
    } catch (_) {
      return null;
    }
  }
}

class _FetchedPlaylist {
  const _FetchedPlaylist({required this.uri, required this.body});

  final Uri uri;
  final String body;
}
