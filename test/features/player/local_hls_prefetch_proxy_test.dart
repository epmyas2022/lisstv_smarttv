import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/data/local_hls_prefetch_proxy.dart';

Future<(int statusCode, String body)> _getText(HttpClient client, Uri uri) async {
  final req = await client.getUrl(uri);
  final res = await req.close();
  final body = await utf8.decoder.bind(res).join();
  return (res.statusCode, body);
}

void main() {
  test('pickBestVariantUri selects highest resolution and bandwidth', () {
    const master = '''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=854x480
480p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080
1080p/index.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=2500000,RESOLUTION=1280x720
720p/index.m3u8
''';

    final best = LocalHlsPrefetchProxy.pickBestVariantUri(
      master,
      Uri.parse('https://cdn.example.com/hls/master.m3u8'),
    );

    expect(
      best.toString(),
      'https://cdn.example.com/hls/1080p/index.m3u8',
    );
  });

  test('rewrites master playlist with all variants sorted highest quality first and prefetches ahead', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;

      if (path == '/master.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=1280x720
/720p.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=4500000,RESOLUTION=1920x1080
/1080p.m3u8
''');
      } else if (path == '/1080p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXTINF:4.0,
/seg3.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/720p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/low0.ts
#EXT-X-ENDLIST
''');
      } else if (path.startsWith('/seg') || path.startsWith('/low')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNotNull);
    expect(localUri!.path, '/master.m3u8');

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (masterStatus, masterBody) = await _getText(client, localUri);
    expect(masterStatus, HttpStatus.ok);
    final v0Pos = masterBody.indexOf('/variant?v=0');
    final v1Pos = masterBody.indexOf('/variant?v=1');
    expect(v0Pos, greaterThan(0));
    expect(v1Pos, greaterThan(v0Pos));
    expect(masterBody.indexOf('RESOLUTION=1920x1080'), lessThan(v0Pos));
    expect(masterBody.indexOf('RESOLUTION=1280x720'), greaterThan(v0Pos));

    // Fetch highest quality variant playlist (v=0 -> /1080p.m3u8)
    final (plStatus, playlist) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/variant?v=0'),
    );
    expect(plStatus, HttpStatus.ok);
    expect(playlist, contains('/seg/0/0.ts'));
    expect(playlist, contains('/seg/0/3.ts'));
    expect(hitCounts['/1080p.m3u8'], 1);
    expect(hitCounts['/720p.m3u8'], isNull);

    // Fetch seg 0 -> should trigger prefetch of seg 1 and 2 (prefetchAhead: 2)
    final (s0Status, s0Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=0'),
    );
    expect(s0Status, HttpStatus.ok);
    expect(s0Body, 'DATA:/seg0.ts');

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(hitCounts['/seg1.ts'], 1);
    expect(hitCounts['/seg2.ts'], 1);
    expect(hitCounts['/seg3.ts'], isNull);

    // Requesting seg 1 serves from cache (upstream hit count stays 1)
    final (s1Status, s1Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=1'),
    );
    expect(s1Status, HttpStatus.ok);
    expect(s1Body, 'DATA:/seg1.ts');
    expect(hitCounts['/seg1.ts'], 1);

    // ExoPlayer can still switch down to variant 1 (720p)
    final (lowPlStatus, lowPl) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/variant?v=1'),
    );
    expect(lowPlStatus, HttpStatus.ok);
    expect(lowPl, contains('/seg/1/0.ts'));
    final (lowSegStatus, lowSegBody) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=1&i=0'),
    );
    expect(lowSegStatus, HttpStatus.ok);
    expect(lowSegBody, 'DATA:/low0.ts');
  });

  test('retries transient 503 segment errors up to maxFetchAttempts and succeeds', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      final count = (hitCounts[path] ?? 0) + 1;
      hitCounts[path] = count;

      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/seg0.ts') {
        if (count <= 2) {
          req.response.statusCode = HttpStatus.serviceUnavailable;
        } else {
          req.response.add(utf8.encode('OK-SEG0'));
        }
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 0,
      maxFetchAttempts: 4,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);
    expect(localUri!.path, '/playlist.m3u8');

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (status, body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=0'),
    );
    expect(status, HttpStatus.ok);
    expect(body, 'OK-SEG0');
    expect(hitCounts['/seg0.ts'], 3);
  });

  test('fails fast on 404 segment without retrying', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/missing.ts
#EXT-X-ENDLIST
''');
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 0,
      maxFetchAttempts: 4,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (status, _) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=0'),
    );
    expect(status, HttpStatus.badGateway);
    expect(hitCounts['/missing.ts'], 1);
  });

  test('returns null for master playlist with separate URI audio track', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      req.response.write('''
#EXTM3U
#EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="ES",URI="audio.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080,AUDIO="aud"
video.m3u8
''');
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy();
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNull);
  });

  test('aborts stale in-flight prefetches when seeking far ahead', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    final slowCompleters = <Completer<void>>[];
    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        final buf = StringBuffer('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n');
        for (var i = 0; i <= 12; i++) {
          buf.writeln('#EXTINF:4.0,');
          buf.writeln('/seg$i.ts');
        }
        buf.writeln('#EXT-X-ENDLIST');
        req.response.write(buf.toString());
        await req.response.close();
      } else if (path == '/seg1.ts' || path == '/seg2.ts') {
        final c = Completer<void>();
        slowCompleters.add(c);
        await Future.any([
          c.future,
          Future<void>.delayed(const Duration(seconds: 5)),
        ]);
        try {
          req.response.add(utf8.encode('SLOW:$path'));
          await req.response.close();
        } catch (_) {}
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });
    addTearDown(() {
      for (final c in slowCompleters) {
        if (!c.isCompleted) c.complete();
      }
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // Fetch seg 0 -> kicks off slow prefetches for seg 1 and 2
    final (s0Status, s0Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=0'),
    );
    expect(s0Status, HttpStatus.ok);
    expect(s0Body, 'DATA:/seg0.ts');

    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(proxy.inFlightPrefetchCount, greaterThan(0));

    // Jump far ahead to seg 10 -> stale prefetches (1, 2) must be aborted quickly
    final sw = Stopwatch()..start();
    final (s10Status, s10Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=10'),
    );
    sw.stop();

    expect(s10Status, HttpStatus.ok);
    expect(s10Body, 'DATA:/seg10.ts');
    expect(sw.elapsedMilliseconds, lessThan(1000));
    expect(proxy.hasInFlightPrefetch(0, 1), isFalse);
    expect(proxy.hasInFlightPrefetch(0, 2), isFalse);
  });

  test('returns null for separate audio master when URI precedes TYPE=AUDIO', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      req.response.write('''
#EXTM3U
#EXT-X-MEDIA:URI="audio.m3u8",TYPE=AUDIO,GROUP-ID="aud",NAME="ES"
#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080,AUDIO="aud"
video.m3u8
''');
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy();
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNull);
  });

  test('rewrites relative URI in non-audio #EXT-X-MEDIA master tags to /raw', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      if (req.uri.path == '/hls/master.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="ES",URI="subs/es.m3u8"
#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080,SUBTITLES="subs"
1080p.m3u8
''');
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy();
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/hls/master.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (status, body) = await _getText(client, localUri!);
    expect(status, HttpStatus.ok);
    expect(body, contains('/raw?u='));
    expect(body, contains(Uri.encodeQueryComponent('http://127.0.0.1:${upstream.port}/hls/subs/es.m3u8')));
  });

  test('aborts mid-body stalled prefetch immediately after headers were sent', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    final stallCompleter = Completer<void>();
    addTearDown(() {
      if (!stallCompleter.isCompleted) stallCompleter.complete();
    });

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        final buf = StringBuffer('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n');
        for (var i = 0; i <= 12; i++) {
          buf.writeln('#EXTINF:4.0,');
          buf.writeln('/seg$i.ts');
        }
        buf.writeln('#EXT-X-ENDLIST');
        req.response.write(buf.toString());
        await req.response.close();
      } else if (path == '/seg1.ts') {
        // Send headers + first chunk immediately, then stall mid-body
        req.response.statusCode = HttpStatus.ok;
        req.response.add(utf8.encode('PARTIAL'));
        await req.response.flush();
        await Future.any([
          stallCompleter.future,
          Future<void>.delayed(const Duration(seconds: 5)),
        ]);
        try {
          await req.response.close();
        } catch (_) {}
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 1,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    await _getText(client, Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=0'));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(proxy.hasInFlightPrefetch(0, 1), isTrue);

    final sw = Stopwatch()..start();
    final (status, body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?v=0&i=10'),
    );
    sw.stop();

    expect(status, HttpStatus.ok);
    expect(body, 'DATA:/seg10.ts');
    expect(sw.elapsedMilliseconds, lessThan(1000));
    expect(proxy.hasInFlightPrefetch(0, 1), isFalse);
  });

  test('strips #EXT-X-I-FRAME-STREAM-INF tags from rewritten master playlist', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      if (req.uri.path == '/master.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-STREAM-INF:PROGRAM-ID=1,BANDWIDTH=1662630,RESOLUTION=1280x720,CODECS="avc1.640020,mp4a.40.2"
/index-v1-a1.m3u8
#EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=167366,RESOLUTION=1280x720,CODECS="avc1.640020",URI="/iframes-v1-a1.m3u8"
''');
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy();
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (status, body) = await _getText(client, localUri!);
    expect(status, HttpStatus.ok);
    expect(body, isNot(contains('#EXT-X-I-FRAME-STREAM-INF')));
    expect(body, contains('#EXT-X-STREAM-INF:'));
    expect(body, contains('/variant?v=0'));
  });

  test('rewrites media playlist segments to .ts URLs and sets explicit headers', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      if (req.uri.path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
      } else if (req.uri.path == '/seg0.ts') {
        req.response.add(utf8.encode('TS-BYTES'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(prefetchAhead: 0);
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (plStatus, playlist) = await _getText(client, localUri!);
    expect(plStatus, HttpStatus.ok);
    expect(playlist, contains('/seg/0/0.ts'));

    final req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    final res = await req.close();
    final body = await utf8.decoder.bind(res).join();
    expect(res.statusCode, HttpStatus.ok);
    expect(res.headers.value(HttpHeaders.contentTypeHeader), 'video/mp2t');
    expect(res.headers.value(HttpHeaders.acceptRangesHeader), 'none');
    expect(body, 'TS-BYTES');
  });

  test('pre-warms first prefetchAhead segments immediately when loading a master variant', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;

      if (path == '/master.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=4500000,RESOLUTION=1920x1080
/1080p.m3u8
''');
      } else if (path == '/1080p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXTINF:4.0,
/seg3.ts
#EXTINF:4.0,
/seg4.ts
#EXT-X-ENDLIST
''');
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 4,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (plStatus, _) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/variant?v=0'),
    );
    expect(plStatus, HttpStatus.ok);

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(hitCounts['/seg0.ts'], 1);
    expect(hitCounts['/seg1.ts'], 1);
    expect(hitCounts['/seg2.ts'], 1);
    expect(hitCounts['/seg3.ts'], 1);
    expect(hitCounts['/seg4.ts'], isNull);
  });

  test('enforces maxCacheBytes budget and handles segments larger than budget without crashing', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXTINF:4.0,
/seg3.ts
#EXTINF:4.0,
/seg4.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/seg4.ts') {
        req.response.add(List<int>.filled(150, 65));
      } else if (path.startsWith('/seg')) {
        req.response.add(List<int>.filled(60, 66));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      maxCachedSegments: 20,
      maxCacheBytes: 100,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (s0Status, _) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    expect(s0Status, HttpStatus.ok);

    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(proxy.cachedBytes, lessThanOrEqualTo(100));

    final (s4Status, s4Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/4.ts'),
    );
    expect(s4Status, HttpStatus.ok);
    expect(s4Body.length, 150);
    expect(proxy.cachedBytes, lessThanOrEqualTo(100));
  });

  test('preserves specific upstream Content-Type and falls back to video/mp2t for generic types', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.m4s
#EXTINF:4.0,
/seg1.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/seg0.m4s') {
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'video/mp4');
        req.response.add(utf8.encode('MP4-BYTES'));
      } else if (path == '/seg1.ts') {
        req.response.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/octet-stream',
        );
        req.response.add(utf8.encode('TS-BYTES'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(prefetchAhead: 2);
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    await Future<void>.delayed(const Duration(milliseconds: 60));

    final req0 = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    final res0 = await req0.close();
    await res0.drain<void>();
    expect(res0.statusCode, HttpStatus.ok);
    expect(res0.headers.contentType?.mimeType, 'video/mp4');

    final req1 = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'),
    );
    final res1 = await req1.close();
    await res1.drain<void>();
    expect(res1.statusCode, HttpStatus.ok);
    expect(res1.headers.contentType?.mimeType, 'video/mp2t');
  });

  test('streams active segment chunks progressively on cache miss before upstream finishes', () async {
    final allowSecondChunk = Completer<void>();
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
      } else if (path == '/seg0.ts') {
        req.response.bufferOutput = false;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'video/mp2t');
        req.response.add(utf8.encode('CHUNK1-'));
        await req.response.flush();
        await allowSecondChunk.future;
        req.response.add(utf8.encode('CHUNK2'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(prefetchAhead: 0);
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    final res = await req.close();
    expect(res.statusCode, HttpStatus.ok);

    final received = StringBuffer();
    final gotFirstChunk = Completer<void>();
    final done = Completer<void>();

    res.transform(utf8.decoder).listen(
      (chunk) {
        received.write(chunk);
        if (received.toString().contains('CHUNK1-') &&
            !gotFirstChunk.isCompleted) {
          gotFirstChunk.complete();
        }
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
    );

    await gotFirstChunk.future.timeout(const Duration(seconds: 2));
    expect(received.toString(), 'CHUNK1-');

    allowSecondChunk.complete();
    await done.future.timeout(const Duration(seconds: 2));
    expect(received.toString(), 'CHUNK1-CHUNK2');
  });

  test('closes cleanly without throwing if upstream aborts mid-stream on cache miss', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
      } else if (path == '/seg0.ts') {
        final socket = await req.response.detachSocket(writeHeaders: false);
        socket.write(
          'HTTP/1.1 200 OK\r\n'
          'Content-Type: video/mp2t\r\n'
          'Content-Length: 1000\r\n'
          '\r\n'
          'PARTIAL',
        );
        await socket.flush();
        socket.destroy();
      } else if (path == '/seg1.ts') {
        req.response.add(utf8.encode('OK-SEG1'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 0,
      maxFetchAttempts: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    try {
      await _getText(
        client,
        Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
      );
    } catch (_) {
      // Mid-stream abort may surface as a client-side HttpException; proxy must stay healthy.
    }

    final (s1Status, s1Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'),
    );
    expect(s1Status, HttpStatus.ok);
    expect(s1Body, 'OK-SEG1');
  });

  test('streams in-flight prefetched segment progressively before upstream finishes', () async {
    final allowSecondChunk = Completer<void>();
    final firstChunkSent = Completer<void>();
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
      } else if (path == '/seg0.ts') {
        req.response.bufferOutput = false;
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'video/mp2t');
        req.response.add(utf8.encode('INFLIGHT1-'));
        await req.response.flush();
        if (!firstChunkSent.isCompleted) firstChunkSent.complete();
        await allowSecondChunk.future;
        req.response.add(utf8.encode('INFLIGHT2'));
        await req.response.close();
      } else if (path == '/seg1.ts') {
        req.response.add(utf8.encode('SEG1'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(prefetchAhead: 2);
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    // Wait until background prefetch of seg0 has received headers + first chunk.
    await firstChunkSent.future.timeout(const Duration(seconds: 2));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(proxy.hasInFlightPrefetch(0, 0), isTrue);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    final res = await req.close().timeout(const Duration(seconds: 2));
    expect(res.statusCode, HttpStatus.ok);

    final received = StringBuffer();
    final gotFirstChunk = Completer<void>();
    final done = Completer<void>();

    res.transform(utf8.decoder).listen(
      (chunk) {
        received.write(chunk);
        if (received.toString().contains('INFLIGHT1-') &&
            !gotFirstChunk.isCompleted) {
          gotFirstChunk.complete();
        }
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
    );

    await gotFirstChunk.future.timeout(const Duration(seconds: 2));
    expect(received.toString(), 'INFLIGHT1-');

    allowSecondChunk.complete();
    await done.future.timeout(const Duration(seconds: 2));
    expect(received.toString(), 'INFLIGHT1-INFLIGHT2');
  });

  test('limits concurrent prefetches to maxConcurrentPrefetches and prioritizes N+1 first', () async {
    var activeSegmentRequests = 0;
    var peakConcurrentRequests = 0;
    final requestOrder = <String>[];

    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        final buf = StringBuffer('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n');
        for (var i = 0; i < 10; i++) {
          buf.writeln('#EXTINF:4.0,');
          buf.writeln('/seg$i.ts');
        }
        buf.writeln('#EXT-X-ENDLIST');
        req.response.write(buf.toString());
        await req.response.close();
        return;
      }

      if (path.startsWith('/seg')) {
        requestOrder.add(path);
        activeSegmentRequests++;
        if (activeSegmentRequests > peakConcurrentRequests) {
          peakConcurrentRequests = activeSegmentRequests;
        }
        await Future<void>.delayed(const Duration(milliseconds: 35));
        activeSegmentRequests--;
        req.response.add(utf8.encode('DATA:$path'));
        await req.response.close();
        return;
      }

      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 8,
      maxConcurrentPrefetches: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    await Future<void>.delayed(const Duration(milliseconds: 450));

    expect(peakConcurrentRequests, lessThanOrEqualTo(2));
    expect(requestOrder, isNotEmpty);
    expect(requestOrder.first, '/seg0.ts');
    expect(requestOrder.indexOf('/seg1.ts'), lessThan(requestOrder.indexOf('/seg5.ts')));
    expect(proxy.effectiveConcurrency, lessThanOrEqualTo(2));
  });

  test('keeps keepBehindSegments in cache after serving so rewind does not re-fetch', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;

      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXTINF:4.0,
/seg3.ts
#EXT-X-ENDLIST
''');
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      keepBehindSegments: 2,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    for (var i = 0; i <= 2; i++) {
      final (status, body) = await _getText(
        client,
        Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/$i.ts'),
      );
      expect(status, HttpStatus.ok);
      expect(body, 'DATA:/seg$i.ts');
    }

    // Rewind to seg1 (within keepBehindSegments: 2 of seg2) -> should hit cache.
    final (rewindStatus, rewindBody) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'),
    );
    expect(rewindStatus, HttpStatus.ok);
    expect(rewindBody, 'DATA:/seg1.ts');
    expect(hitCounts['/seg1.ts'], 1);
  });

  test('aborts stalled mid-segment chunk after chunkStallTimeout and retries cleanly', () async {
    var seg0Attempts = 0;
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
        return;
      }

      if (path == '/seg0.ts') {
        seg0Attempts++;
        if (seg0Attempts == 1) {
          req.response.bufferOutput = false;
          req.response.add(utf8.encode('PARTIAL-'));
          await req.response.flush();
          // Intentionally hang until client aborts after chunkStallTimeout.
          await Future<void>.delayed(const Duration(seconds: 5));
          try {
            await req.response.close();
          } catch (_) {}
          return;
        }
        req.response.add(utf8.encode('RECOVERED-SEG0'));
        await req.response.close();
        return;
      }

      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 1,
      maxConcurrentPrefetches: 1,
      maxFetchAttempts: 3,
      retryBaseDelay: const Duration(milliseconds: 10),
      chunkStallTimeout: const Duration(milliseconds: 120),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    // Wait enough for background prefetch attempt 1 to stall (120ms) and retry attempt 2 to cache seg0.
    await Future<void>.delayed(const Duration(milliseconds: 350));

    // Background prefetch itself must have retried and cached seg0 BEFORE any client request.
    expect(seg0Attempts, 2);
    expect(proxy.cachedAheadSegments, 1);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (status, body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    expect(status, HttpStatus.ok);
    expect(body, 'RECOVERED-SEG0');
    // Served from cache -> still 2 attempts total.
    expect(seg0Attempts, 2);
  });

  test('seek clears stale queue and prioritizes new target + 1 without leaking concurrency slots', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;

      if (path == '/media.m3u8') {
        final buf = StringBuffer('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n');
        for (var i = 0; i < 12; i++) {
          buf.writeln('#EXTINF:4.0,');
          buf.writeln('/seg$i.ts');
        }
        buf.writeln('#EXT-X-ENDLIST');
        req.response.write(buf.toString());
        await req.response.close();
        return;
      }

      if (path == '/seg0.ts' || path == '/seg1.ts') {
        await Future<void>.delayed(const Duration(seconds: 2));
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      try {
        req.response.add(utf8.encode('DATA:$path'));
        await req.response.close();
      } catch (_) {}
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 4,
      maxConcurrentPrefetches: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    // Let seg0/seg1 start slowly, then seek straight to seg8.
    await Future<void>.delayed(const Duration(milliseconds: 40));

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    final (s8Status, s8Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/8.ts'),
    );
    expect(s8Status, HttpStatus.ok);
    expect(s8Body, 'DATA:/seg8.ts');

    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(hitCounts['/seg9.ts'], 1);
    expect(hitCounts['/seg10.ts'], 1);
    expect(proxy.hasInFlightPrefetch(0, 0), isFalse);
    expect(proxy.hasInFlightPrefetch(0, 1), isFalse);
  });

  test('tracks cachedAheadSegments and cachedAheadSeconds from #EXTINF durations', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:6
#EXTINF:6.0,
/seg0.ts
#EXTINF:6.5,
/seg1.ts
#EXTINF:5.5,
/seg2.ts
#EXT-X-ENDLIST
''');
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    expect(localUri, isNotNull);

    await proxy.waitForBufferCushion(
      minSegments: 2,
      minSeconds: 12.0,
      maxWait: const Duration(seconds: 2),
    );

    expect(proxy.cachedAheadSegments, greaterThanOrEqualTo(2));
    expect(proxy.cachedAheadSeconds, greaterThanOrEqualTo(12.5));
  });

  test('waitForBufferCushion resolves early when minSegments and minSeconds are reached', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
        return;
      }
      if (path.startsWith('/seg')) {
        await Future<void>.delayed(const Duration(milliseconds: 35));
        req.response.add(utf8.encode('DATA:$path'));
        await req.response.close();
        return;
      }
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final sw = Stopwatch()..start();
    await proxy.waitForBufferCushion(
      minSegments: 2,
      minSeconds: 8.0,
      maxWait: const Duration(seconds: 4),
    );
    sw.stop();

    expect(sw.elapsedMilliseconds, lessThan(1500));
    expect(proxy.cachedAheadSegments, greaterThanOrEqualTo(2));
    expect(proxy.cachedAheadSeconds, greaterThanOrEqualTo(8.0));
  });

  test('waitForBufferCushion respects maxWait cap on very slow host', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
        return;
      }
      if (path.startsWith('/seg')) {
        await Future<void>.delayed(const Duration(seconds: 2));
        try {
          req.response.add(utf8.encode('DATA:$path'));
          await req.response.close();
        } catch (_) {}
        return;
      }
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final sw = Stopwatch()..start();
    await proxy.waitForBufferCushion(
      minSegments: 3,
      minSeconds: 12.0,
      maxWait: const Duration(milliseconds: 150),
    );
    sw.stop();

    expect(sw.elapsedMilliseconds, lessThan(800));
  });

  test('waitForBufferCushion clamps target at end of playlist instead of waiting maxWait', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXT-X-ENDLIST
''');
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 4,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final sw = Stopwatch()..start();
    await proxy.waitForBufferCushion(
      minSegments: 3,
      minSeconds: 12.0,
      maxWait: const Duration(seconds: 4),
    );
    sw.stop();

    expect(sw.elapsedMilliseconds, lessThan(1000));
    expect(proxy.cachedAheadSegments, 2);
    expect(proxy.cachedAheadSeconds, 8.0);
  });

  test('never evicts immediate N+1 segments when distant prefetches exceed maxCacheBytes', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      hitCounts[path] = (hitCounts[path] ?? 0) + 1;
      if (path == '/media.m3u8') {
        final buf = StringBuffer('#EXTM3U\n#EXT-X-VERSION:3\n#EXT-X-TARGETDURATION:4\n');
        for (var i = 0; i < 8; i++) {
          buf.writeln('#EXTINF:4.0,');
          buf.writeln('/seg$i.ts');
        }
        buf.writeln('#EXT-X-ENDLIST');
        req.response.write(buf.toString());
      } else if (path.startsWith('/seg')) {
        // Each segment is 100 bytes; maxCacheBytes is 250 bytes (fits 2 segments max).
        req.response.add(List<int>.filled(100, 65));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 6,
      maxCacheBytes: 250,
      maxConcurrentPrefetches: 2,
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    await Future<void>.delayed(const Duration(milliseconds: 250));

    // Immediate segments seg0 and seg1 must remain cached instead of being evicted by seg4/seg5.
    expect(proxy.cachedAheadSegments, greaterThanOrEqualTo(2));
    expect(proxy.cachedBytes, lessThanOrEqualTo(250));

    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final (s0Status, _) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    expect(s0Status, HttpStatus.ok);
    expect(hitCounts['/seg0.ts'], 1);
  });

  test('prefetch rejects 0-byte responses, retries, and never caches empty segments', () async {
    final hitCounts = <String, int>{};
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      final count = (hitCounts[path] ?? 0) + 1;
      hitCounts[path] = count;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/seg0.ts') {
        if (count == 1) {
          req.response.statusCode = HttpStatus.ok;
          // 0-byte body
        } else {
          req.response.add(utf8.encode('VALID-SEG0'));
        }
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 1,
      maxFetchAttempts: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));

    final client = HttpClient();
    addTearDown(() => client.close(force: true));
    final (status, body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
    );
    expect(status, HttpStatus.ok);
    expect(body, 'VALID-SEG0');
    expect(hitCounts['/seg0.ts'], 2);
  });

  test('aborts downstream socket instead of clean EOF when chunked upstream stalls on cache miss', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));
    final stallGate = Completer<void>();
    addTearDown(() {
      if (!stallGate.isCompleted) stallGate.complete();
    });

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:4.0,
/seg1.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
      } else if (path == '/seg0.ts') {
        req.response.bufferOutput = false;
        req.response.headers.chunkedTransferEncoding = true;
        req.response.add(utf8.encode('PARTIAL'));
        await req.response.flush();
        await Future.any([
          stallGate.future,
          Future<void>.delayed(const Duration(seconds: 5)),
        ]);
        try {
          await req.response.close();
        } catch (_) {}
      } else if (path == '/seg1.ts') {
        req.response.add(utf8.encode('OK-SEG1'));
        await req.response.close();
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 0,
      chunkStallTimeout: const Duration(milliseconds: 60),
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    var threw = false;
    try {
      await _getText(
        client,
        Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
      );
    } catch (_) {
      threw = true;
    }
    expect(threw, isTrue);

    final (s1Status, s1Body) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'),
    );
    expect(s1Status, HttpStatus.ok);
    expect(s1Body, 'OK-SEG1');
  });

  test('aborts downstream socket when joined in-flight chunked prefetch stalls mid-stream', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));
    final stallGate = Completer<void>();
    addTearDown(() {
      if (!stallGate.isCompleted) stallGate.complete();
    });

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXT-X-ENDLIST
''');
        await req.response.close();
      } else if (path == '/seg0.ts') {
        req.response.bufferOutput = false;
        req.response.headers.chunkedTransferEncoding = true;
        req.response.add(utf8.encode('PARTIAL'));
        await req.response.flush();
        await Future.any([
          stallGate.future,
          Future<void>.delayed(const Duration(seconds: 5)),
        ]);
        try {
          await req.response.close();
        } catch (_) {}
      } else {
        req.response.statusCode = HttpStatus.notFound;
        await req.response.close();
      }
    });

    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 1,
      chunkStallTimeout: const Duration(milliseconds: 80),
      retryBaseDelay: const Duration(milliseconds: 10),
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    var threw = false;
    try {
      await _getText(
        client,
        Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'),
      );
    } catch (_) {
      threw = true;
    }
    expect(threw, isTrue);
    expect(proxy.cachedBytes, 0);
  });

  test('falls back to lower quality variant when primary segment is a 70-byte hollow PNG or 404', () async {
    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    // Minimal 70-byte fake PNG header with NO MPEG-TS payload behind it
    final hollowPng = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      ...List<int>.filled(62, 0x00),
    ]);

    // Valid MPEG-TS bytes (4 x 188-byte packets starting with 0x47) disguised with 70-byte PNG prefix
    final validTsPayload = Uint8List(188 * 4);
    for (var p = 0; p < 4; p++) {
      validTsPayload[p * 188] = 0x47;
      validTsPayload[p * 188 + 1] = p + 1;
    }
    final validDisguisedPng = Uint8List.fromList([...hollowPng, ...validTsPayload]);

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/master.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-STREAM-INF:BANDWIDTH=3000000,RESOLUTION=1920x1080
/1080p.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=1500000,RESOLUTION=1280x720
/720p.m3u8
#EXT-X-STREAM-INF:BANDWIDTH=700000,RESOLUTION=852x480
/480p.m3u8
''');
      } else if (path == '/1080p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:10
#EXTINF:10.010,
/1080/seg0.png
#EXTINF:10.010,
/1080/seg1.png
#EXTINF:10.010,
/1080/seg2.png
#EXT-X-ENDLIST
''');
      } else if (path == '/720p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:10
#EXTINF:10.010,
/720/seg0.png
#EXTINF:10.010,
/720/seg1.png
#EXTINF:10.010,
/720/seg2.png
#EXT-X-ENDLIST
''');
      } else if (path == '/480p.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:10
#EXTINF:10.010,
/480/seg0.png
#EXTINF:10.010,
/480/seg1.png
#EXTINF:10.010,
/480/seg2.png
#EXT-X-ENDLIST
''');
      } else if (path == '/1080/seg0.png') {
        // Hollow 70-byte PNG (no video)
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
        req.response.headers.contentLength = hollowPng.length;
        req.response.add(hollowPng);
      } else if (path == '/720/seg0.png') {
        // Healthy 720p disguised segment
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
        req.response.headers.contentLength = validDisguisedPng.length;
        req.response.add(validDisguisedPng);
      } else if (path == '/1080/seg1.png' || path == '/720/seg1.png') {
        // Both 1080p and 720p are 404 -> must fall back to 480p!
        req.response.statusCode = HttpStatus.notFound;
      } else if (path == '/480/seg1.png') {
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
        req.response.headers.contentLength = validDisguisedPng.length;
        req.response.add(validDisguisedPng);
      } else if (path == '/1080/seg2.png') {
        // Healthy 1080p segment
        req.response.headers.set(HttpHeaders.contentTypeHeader, 'image/png');
        req.response.headers.contentLength = validDisguisedPng.length;
        req.response.add(validDisguisedPng);
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final unrecoverableInFallback = <int>[];
    final servedInFallback = <int>[];
    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 3,
      maxFetchAttempts: 2,
      retryBaseDelay: const Duration(milliseconds: 10),
      onUnrecoverableSegment: (_, segIdx, __, ___) =>
          unrecoverableInFallback.add(segIdx),
      onSegmentServed: (_, segIdx) => servedInFallback.add(segIdx),
    );
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // Load v=0 (1080p)
    final (plStatus, _) = await _getText(
      client,
      Uri.parse('http://127.0.0.1:${proxy.port}/variant?v=0'),
    );
    expect(plStatus, HttpStatus.ok);

    await Future<void>.delayed(const Duration(milliseconds: 180));

    // seg0 (hollow PNG in 1080p) -> recovered from 720p, stripped to pure TS, MIME video/mp2t
    final req0 = await client.getUrl(Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/0.ts'));
    final res0 = await req0.close();
    final bytes0 = await res0.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
    expect(res0.statusCode, HttpStatus.ok);
    expect(res0.headers.contentType?.mimeType, 'video/mp2t');
    expect(bytes0.length, validTsPayload.length);
    expect(bytes0[0], 0x47);

    // seg1 (404 in 1080p & 720p) -> recovered from 480p
    final req1 = await client.getUrl(Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'));
    final res1 = await req1.close();
    final bytes1 = await res1.fold<List<int>>(<int>[], (a, b) => a..addAll(b));
    expect(res1.statusCode, HttpStatus.ok);
    expect(res1.headers.contentType?.mimeType, 'video/mp2t');
    expect(bytes1.length, validTsPayload.length);
    expect(bytes1[0], 0x47);
    expect(unrecoverableInFallback, isEmpty);
    expect(servedInFallback, containsAll(<int>[0, 1]));
  });

  test('uses bounded default timeouts and retries and notifies onUnrecoverableSegment when all variants fail', () async {
    final defaultsProxy = LocalHlsPrefetchProxy();
    expect(defaultsProxy.maxFetchAttempts, 2);
    expect(defaultsProxy.connectionTimeout, const Duration(seconds: 5));
    expect(defaultsProxy.responseHeaderTimeout, const Duration(seconds: 6));
    expect(defaultsProxy.chunkStallTimeout, const Duration(seconds: 5));

    final upstream = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => upstream.close(force: true));

    upstream.listen((req) async {
      final path = req.uri.path;
      if (path == '/media.m3u8') {
        req.response.write('''
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:4
#EXTINF:4.0,
/seg0.ts
#EXTINF:5.0,
/seg1.ts
#EXTINF:4.0,
/seg2.ts
#EXT-X-ENDLIST
''');
      } else if (path == '/seg0.ts' || path == '/seg2.ts') {
        req.response.add(List<int>.filled(564, 0x47));
      } else {
        req.response.statusCode = HttpStatus.badGateway;
      }
      await req.response.close();
    });

    final unrecoverableCalls = <(int, int, double, double)>[];
    final proxy = LocalHlsPrefetchProxy(
      prefetchAhead: 0,
      maxFetchAttempts: 1,
      retryBaseDelay: const Duration(milliseconds: 5),
      onUnrecoverableSegment: (vIdx, sIdx, startSec, durSec) {
        unrecoverableCalls.add((vIdx, sIdx, startSec, durSec));
      },
    );
    addTearDown(proxy.dispose);

    await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/media.m3u8'),
    );

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // Request dead seg1 (start=4.0, duration=5.0)
    final req1 = await client.getUrl(Uri.parse('http://127.0.0.1:${proxy.port}/seg/0/1.ts'));
    final res1 = await req1.close();
    await res1.drain<void>();
    expect(res1.statusCode, HttpStatus.badGateway);

    expect(unrecoverableCalls.length, 1);
    expect(unrecoverableCalls.first, (0, 1, 4.0, 5.0));
  });
}
