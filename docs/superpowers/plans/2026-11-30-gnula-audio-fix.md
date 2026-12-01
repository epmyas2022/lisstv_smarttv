# Gnula Audio Fix on Smart TV Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restore audio playback for all Gnula streams on Google TV by bypassing `LocalHlsPrefetchProxy` for direct-segment and Gnula sources while hardening `LocalHlsPrefetchProxy` for proxied providers.

**Architecture:** Extract a pure, unit-tested `shouldUseLocalHlsProxy(...)` policy helper in `player_controller.dart` and wire it into `PlayerScreen._initVideo` so Gnula (including MinIO-cached `?path=...` manifests) and any `directSegments: true` source play directly via Media3/ExoPlayer with `effectiveHeaders` intact. In parallel, harden `LocalHlsPrefetchProxy` to strip `#EXT-X-I-FRAME-STREAM-INF` trick-play lines from master playlists and serve segments under `.ts` paths with explicit headers.

**Tech Stack:** Flutter (Dart), `video_player` 2.9.5 (AndroidX Media3 1.9.2 / ExoPlayer), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-30-gnula-audio-fix-design.md`

## Global Constraints

- Platform: Flutter on Android TV / Google TV (`video_player` 2.9.5 / Media3 1.9.2).
- Do not change the playback library (`video_player` / Media3) or modify the `web/liss-tv` backend.
- Preserve `effectiveHeaders` (such as `Referer`) whenever playing directly without `LocalHlsPrefetchProxy`.
- Keep `LocalHlsPrefetchProxy` active and passing all existing tests for proxied providers (`megadede`, `seriesmetro`, `sololatino`).

## Review Focus

- **MinIO-cached Gnula manifests without `directSegments`:** When `StreamSource.directSegments` is `false` and the URL is `/api/video/m3u8?path=...` (no `directSegments=true` query param), `shouldUseLocalHlsProxy` must still return `false` if `provider` (with mixed case or surrounding whitespace, e.g. `' Gnula '`) is `gnula`.
- **Fallback and runtime recovery paths:** Switching to `fallbackUrl` or recovering via `_handleRuntimeError` must still respect `shouldUseLocalHlsProxy` and never re-enable the proxy for Gnula.
- **Query parameter casing / encoding:** URLs containing `directSegments=true` regardless of query parameter position or casing must disable the local proxy.
- **Non-Gnula proxied streams:** Streams from `megadede`, `seriesmetro`, `sololatino` (or `provider == null`) with `directSegments == false` must continue using `LocalHlsPrefetchProxy`.
- **Legacy `/seg?v=&i=` requests alongside `/seg/<v>/<i>.ts`:** `LocalHlsPrefetchProxy` must emit `/seg/<v>/<i>.ts` in rewritten playlists, serve `Content-Type: video/mp2t` and `Accept-Ranges: none`, and strip `#EXT-X-I-FRAME-STREAM-INF` without dropping `#EXT-X-STREAM-INF` variants or `#EXT-X-MEDIA` non-audio tags.

---

### Task 1: Add `shouldUseLocalHlsProxy` policy and wire it into `PlayerScreen`

**Files:**
- Modify: `lib/features/player/presentation/controllers/player_controller.dart:13-25`
- Modify: `lib/features/player/presentation/screens/player_screen.dart:193-236`
- Test: `test/features/player/player_controller_test.dart`

**Interfaces:**
- Consumes: `StreamSource` (`lib/features/player/domain/entities/stream_source.dart`)
- Produces:
  ```dart
  bool shouldUseLocalHlsProxy({
    required String url,
    StreamSource? source,
    String? provider,
  })
  ```

- [ ] **Step 1: Write failing unit tests for `shouldUseLocalHlsProxy`**

Add tests in `test/features/player/player_controller_test.dart`:

```dart
  group('shouldUseLocalHlsProxy', () {
    test('returns false when StreamSource.directSegments is true', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=https%3A%2F%2Fcdn.test%2Fmaster.m3u8',
          source: const StreamSource(directSegments: true),
          provider: 'megadede',
        ),
        isFalse,
      );
    });

    test('returns false when URL contains directSegments=true query param', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=abc&directSegments=true&referer=x',
          source: const StreamSource(directSegments: false),
          provider: 'megadede',
        ),
        isFalse,
      );
    });

    test('returns false for gnula provider even on MinIO cached path without directSegments', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?path=visionquest-1x02',
          source: const StreamSource(directSegments: false),
          provider: ' Gnula ',
        ),
        isFalse,
      );
    });

    test('returns true for non-gnula proxied providers when directSegments is false', () {
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?url=https%3A%2F%2Fcdn.test%2Fmaster.m3u8',
          source: const StreamSource(directSegments: false),
          provider: 'megadede',
        ),
        isTrue,
      );
      expect(
        shouldUseLocalHlsProxy(
          url: 'https://lisstv.isaacdev.site/api/video/m3u8?path=movie-1',
          source: null,
          provider: null,
        ),
        isTrue,
      );
    });
  });
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/player/player_controller_test.dart`
Expected: FAIL with undefined function `shouldUseLocalHlsProxy`.

- [ ] **Step 3: Implement `shouldUseLocalHlsProxy` in `player_controller.dart` and wire into `PlayerScreen._initVideo`**

In `lib/features/player/presentation/controllers/player_controller.dart`, add top-level function:
`bool shouldUseLocalHlsProxy({required String url, StreamSource? source, String? provider})`
Return `false` if:
- `source?.directSegments == true`, or
- `provider?.trim().toLowerCase() == 'gnula'`, or
- `Uri.tryParse(url)?.queryParameters.entries.any((e) => e.key.toLowerCase() == 'directsegments' && e.value.toLowerCase() == 'true') == true` (with fallback `url.toLowerCase().contains('directsegments=true')`).
Otherwise return `true`.

In `lib/features/player/presentation/screens/player_screen.dart` inside `_initVideo` (around lines 205-228), compute:
```dart
final useLocalProxy = allowPrefetchProxy &&
    shouldUseLocalHlsProxy(
      url: url,
      source: _streamSource,
      provider: _activeRequest?.provider ?? widget.request.provider,
    );
```
Replace `if (isHls && allowPrefetchProxy)` with `if (isHls && useLocalProxy)`. Ensure `effectiveHeaders` remains `headers` when `useLocalProxy` is `false`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/player/player_controller_test.dart`
Expected: PASS (all tests green).

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/presentation/controllers/player_controller.dart lib/features/player/presentation/screens/player_screen.dart test/features/player/player_controller_test.dart
git commit -m "fix(player): bypass LocalHlsPrefetchProxy for Gnula and direct-segment streams"
```

---

### Task 2: Harden `LocalHlsPrefetchProxy` (strip `#EXT-X-I-FRAME-STREAM-INF` and serve `.ts` segment URLs)

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart:205-221,341-349,505-535,585-594`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Consumes: none
- Produces:
  - `LocalHlsPrefetchProxy._rewriteMasterPlaylist`: strips `#EXT-X-I-FRAME-STREAM-INF:` lines while preserving `#EXT-X-STREAM-INF:` variants and non-audio `#EXT-X-MEDIA:` tags.
  - `LocalHlsPrefetchProxy._rewriteMediaPlaylist`: emits `$proxyBase/seg/$variantIdx/$idx.ts`.
  - `LocalHlsPrefetchProxy._handleRequest`: serves `/seg/<v>/<i>.ts` (and keeps `/seg?v=<v>&i=<i>` working) with `Content-Type: video/mp2t` and `Accept-Ranges: none`.

- [ ] **Step 1: Write failing tests in `test/features/player/local_hls_prefetch_proxy_test.dart`**

Add two tests covering:
1. Stripping `#EXT-X-I-FRAME-STREAM-INF` from rewritten master playlists while keeping `#EXT-X-STREAM-INF` variants:
```dart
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
```
2. Serving `.ts` segment URLs (`/seg/0/0.ts`) with `Content-Type: video/mp2t` and `Accept-Ranges: none`:
```dart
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL on the two new tests (`#EXT-X-I-FRAME-STREAM-INF` still present, `/seg/0/0.ts` not emitted/handled).

- [ ] **Step 3: Update `LocalHlsPrefetchProxy` and update existing playlist assertions**

In `lib/features/player/data/local_hls_prefetch_proxy.dart`:
1. In `_rewriteMasterPlaylist`: skip any line starting with `#EXT-X-I-FRAME-STREAM-INF:` (remove it from `headerLines` instead of rewriting to `/raw`).
2. In `_rewriteMediaPlaylist`: emit `out.writeln('$proxyBase/seg/$variantIdx/$idx.ts');`.
3. In `_handleRequest`: match `RegExp(r'^/seg/(\d+)/(\d+)\.ts$')` to parse `variantIdx` and `segIdx` and delegate to `_serveSegment`, while keeping the existing `if (path == '/seg')` query-param handler for backwards compatibility.
4. In `_serveSegment`: explicitly set `HttpHeaders.acceptRangesHeader` to `'none'` alongside `Content-Type: video/mp2t`.

In `test/features/player/local_hls_prefetch_proxy_test.dart`, update the existing playlist-string assertions in the first multi-variant test (`contains('/seg?v=0&i=0')` -> `contains('/seg/0/0.ts')`, `contains('/seg?v=0&i=3')` -> `contains('/seg/0/3.ts')`, `contains('/seg?v=1&i=0')` -> `contains('/seg/1/0.ts')`).

- [ ] **Step 4: Run full player test suite and static analysis**

Run: `flutter test test/features/player/` and `flutter analyze lib/features/player/ test/features/player/`
Expected: All tests PASS and `flutter analyze` reports zero issues.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "fix(player): strip I-frame playlists and serve .ts segment paths in HLS proxy"
```
