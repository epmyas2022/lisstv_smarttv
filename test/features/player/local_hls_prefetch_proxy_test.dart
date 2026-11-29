import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/data/local_hls_prefetch_proxy.dart';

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

  test('LocalHlsPrefetchProxy resolves max quality, rewrites segments, and prefetches ahead', () async {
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
      } else if (path.startsWith('/seg')) {
        req.response.add(utf8.encode('DATA:$path'));
      } else {
        req.response.statusCode = HttpStatus.notFound;
      }
      await req.response.close();
    });

    final proxy = LocalHlsPrefetchProxy(prefetchAhead: 3);
    addTearDown(proxy.dispose);

    final localUri = await proxy.start(
      manifestUri: Uri.parse('http://127.0.0.1:${upstream.port}/master.m3u8'),
    );
    expect(localUri, isNotNull);

    final client = HttpClient();
    addTearDown(() => client.close(force: true));

    // Fetch rewritten playlist
    final plReq = await client.getUrl(localUri!);
    final plRes = await plReq.close();
    final playlist = await utf8.decoder.bind(plRes).join();
    expect(playlist, contains('/seg?i=0'));
    expect(playlist, contains('/seg?i=3'));
    expect(hitCounts['/1080p.m3u8'], 1);
    expect(hitCounts['/720p.m3u8'], isNull);

    // Fetch seg 0 -> should trigger prefetch of seg 1, 2, 3
    final s0Req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?i=0'),
    );
    final s0Res = await s0Req.close();
    final s0Body = await utf8.decoder.bind(s0Res).join();
    expect(s0Body, 'DATA:/seg0.ts');

    // Allow background prefetches to complete
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(hitCounts['/seg1.ts'], 1);
    expect(hitCounts['/seg2.ts'], 1);
    expect(hitCounts['/seg3.ts'], 1);

    // Requesting seg 1 should serve from cache (upstream hit count stays 1)
    final s1Req = await client.getUrl(
      Uri.parse('http://127.0.0.1:${proxy.port}/seg?i=1'),
    );
    final s1Res = await s1Req.close();
    final s1Body = await utf8.decoder.bind(s1Res).join();
    expect(s1Body, 'DATA:/seg1.ts');
    expect(hitCounts['/seg1.ts'], 1);
  });
}
