# Gnula High-Quality Concurrent HLS Prefetch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restore smooth, high-quality (1080p) HLS playback on Gnula and slow-bandwidth streams in `lisstv_smarttv` by re-enabling and upgrading `LocalHlsPrefetchProxy` without regressing Gnula audio on Google TV.

**Architecture:** Upgrade `LocalHlsPrefetchProxy` in Dart to prefetch 4 segments concurrently (`maxConnectionsPerHost: 8`), pre-warm the first segments when a master variant is selected, bound in-memory cache by both segment count (`20`) and total byte budget (`48 MB`), preserve specific upstream `Content-Type` headers, and stream cache-miss segments progressively to ExoPlayer. Re-enable the proxy for Gnula / `directSegments` in `player_controller.dart` while keeping `PlaybackRecoveryPolicy.retryDirectWithoutProxy` and `_hasSeparateAudioTrack` as safety nets, then verify with a release APK on the connected Xiaomi TV.

**Tech Stack:** Flutter 3 / Dart (`dart:io` `HttpServer` & `HttpClient`), `video_player` 2.9.5 (Media3 / ExoPlayer 1.9.2), Riverpod, `flutter_test`, ADB.

**Spec:** `docs/superpowers/specs/2026-12-01-gnula-hls-prefetch-design.md`

## Global Constraints

- Platform: Flutter on Android TV / Google TV (`video_player` 2.9.5 / Media3 1.9.2).
- Quality: Keep `preferMaxQuality: true` (no 720p cap).
- Audio: Must NOT lose audio on Gnula streams (SaveFiles, Vidara, MinIO-cached manifests) on Xiaomi TV (`MiTV-AXFU0`).
- Memory safety: Bound proxy cache by both segment count (`20`) and byte budget (`48 MB`) to prevent OOM on Android TV.
- TV testing builds: Always build and install the APK in **release** mode (`flutter build apk --release`) when testing on the TV.
- Do not modify backend `web/liss-tv` or break `megadede`, `seriesmetro`, or `sololatino`.

## Review Focus

- **Single segment larger than `maxCacheBytes`:** If one segment exceeds `maxCacheBytes`, caching it must evict older entries without entering an infinite loop or crashing, and may skip storing it in `_cache` while still serving it. (Pinned in Task 1 test.)
- **Upstream generic `Content-Type` (`application/octet-stream` / missing) vs specific (`video/mp4`, `audio/aac`):** Generic or absent upstream `Content-Type` must fall back to `video/mp2t`, while specific media MIME types must be preserved verbatim. (Pinned in Task 1 test.)
- **Mid-stream failure during progressive cache-miss streaming:** If upstream drops after headers/first chunk were already written to `request.response`, the proxy must NOT attempt to overwrite HTTP status headers or retry into an already-started response; it must close cleanly. (Pinned in Task 2 test.)
- **Transient 503 before first byte on cache-miss streaming:** If upstream returns `503` before any body byte is streamed, the proxy must still retry up to `maxFetchAttempts` and succeed without sending premature headers. (Pinned in Task 2 test.)
- **Master playlist with separate audio tracks (`#EXT-X-MEDIA:TYPE=AUDIO` + `URI`):** Even with `shouldUseLocalHlsProxy` returning `true` for Gnula, `LocalHlsPrefetchProxy.start` must still return `null` so ExoPlayer plays directly and preserves separate audio tracks. (Already pinned in `local_hls_prefetch_proxy_test.dart`; re-verified in Task 4.)

---

### Task 1: Upgrade `LocalHlsPrefetchProxy` Cache Budget, Variant Pre-Warming, and Upstream MIME Preservation

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Produces:
  - `LocalHlsPrefetchProxy({bool preferMaxQuality = true, int prefetchAhead = 4, int maxCachedSegments = 20, int maxCacheBytes = 48 * 1024 * 1024, int maxFetchAttempts = 4, Duration retryBaseDelay = const Duration(milliseconds: 250)})`
  - `int get cachedBytes`
  - Internal `_CachedSegment(Uint8List bytes, String contentType)` stored in `_cache` and returned by `_fetchSegment(...)`.

- [ ] **Step 1: Write failing tests in `test/features/player/local_hls_prefetch_proxy_test.dart`**

Add tests verifying:
1. `pre-warms first prefetchAhead segments immediately when loading a master variant`:
   - Start proxy on a master playlist with 1 variant containing 5 segments (`seg0..seg4`), `prefetchAhead: 4`.
   - Request `/variant?v=0`, wait `80ms` without requesting any segment.
   - Assert `hitCounts['/seg0.ts'] == 1`, `hitCounts['/seg1.ts'] == 1`, `hitCounts['/seg2.ts'] == 1`, `hitCounts['/seg3.ts'] == 1`, and `hitCounts['/seg4.ts'] == null`.
2. `enforces maxCacheBytes budget and handles segments larger than budget without crashing`:
   - Start proxy with `prefetchAhead: 3`, `maxCachedSegments: 20`, `maxCacheBytes: 100`.
   - Upstream serves `seg0..seg3` each 60 bytes, and `seg4` with 150 bytes (larger than `maxCacheBytes`).
   - Request `seg0` and wait `80ms`; assert `proxy.cachedBytes <= 100`.
   - Request `seg4`; assert status `200`, body length `150`, and `proxy.cachedBytes <= 100`.
3. `preserves specific upstream Content-Type and falls back to video/mp2t for generic types`:
   - Upstream serves `seg0.ts` with `Content-Type: video/mp4` and `seg1.ts` with `Content-Type: application/octet-stream`.
   - Request `/seg/0/0.ts` and assert response `contentType.mimeType == 'video/mp4'`.
   - Request `/seg/0/1.ts` and assert response `contentType.mimeType == 'video/mp2t'`.

- [ ] **Step 2: Run the new tests to verify they fail**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL (`maxCacheBytes` / `cachedBytes` not defined, variant not pre-warmed, `video/mp4` overwritten to `video/mp2t`).

- [ ] **Step 3: Implement cache byte budget, variant pre-warming, and MIME preservation in `lib/features/player/data/local_hls_prefetch_proxy.dart`**

- Update constructor defaults: `prefetchAhead = 4`, `maxCachedSegments = 20`, add `this.maxCacheBytes = 48 * 1024 * 1024`, and set `_httpClient.maxConnectionsPerHost = 8`.
- Introduce `_CachedSegment({required Uint8List bytes, required String contentType})` and helper `String _resolveSegmentContentType(ContentType? upstream)`: return `upstream.mimeType` when non-empty and not in `{'application/octet-stream', 'text/plain', 'binary/octet-stream'}`, otherwise `'video/mp2t'`.
- Replace `LinkedHashMap<_SegmentKey, Uint8List>` with `LinkedHashMap<_SegmentKey, _CachedSegment>`, track `_cachedBytes` on insert/remove/evict/clear, expose `int get cachedBytes => _cachedBytes;`.
- In `_storeInCache(_SegmentKey key, _CachedSegment segment)`: if `maxCacheBytes > 0 && segment.bytes.length > maxCacheBytes`, do not store in `_cache`; otherwise insert, update `_cachedBytes`, and call `_pruneCache()` which evicts oldest entries while `_cache.length > maxCachedSegments || (maxCacheBytes > 0 && _cachedBytes > maxCacheBytes)`.
- In `_ensureVariantLoaded`: after caching `_variantPlaylists[variantIdx] = rewritten`, call `_prefetchUpcoming(variantIdx, -1)`.
- In `_serveSegment`: write `segment.contentType` to `HttpHeaders.contentTypeHeader`.

- [ ] **Step 4: Run tests to verify all pass**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: PASS (all existing + new tests pass).

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "perf(player): upgrade HLS proxy prefetch concurrency, byte-bounded cache, and MIME preservation"
```

---

### Task 2: Progressive Streaming Pass-Through on Cache Miss in `LocalHlsPrefetchProxy`

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Consumes: `_resolveSegmentContentType(ContentType? upstream)`, `_prefetchUpcoming(int variantIdx, int currentIdx)` from Task 1.
- Produces: Internal `_streamSegmentOnMiss(HttpRequest request, Uri segmentUri)` invoked in `_serveSegment` when a segment is neither in `_cache` nor in `_inFlight`.

- [ ] **Step 1: Write failing tests in `test/features/player/local_hls_prefetch_proxy_test.dart`**

Add tests verifying:
1. `streams active segment chunks progressively on cache miss before upstream finishes`:
   - Upstream holds a `Completer<void> allowSecondChunk` on `/seg0.ts`: writes `'CHUNK1-'`, flushes, awaits `allowSecondChunk.future`, writes `'CHUNK2'`, closes.
   - Start proxy with `prefetchAhead: 0`.
   - Client requests `/seg/0/0.ts` and listens to response stream.
   - Assert client receives `'CHUNK1-'` *before* `allowSecondChunk.complete()` is called; then complete `allowSecondChunk` and assert full body is `'CHUNK1-CHUNK2'`.
2. `retries transient 503 before first byte during cache-miss streaming and succeeds`:
   - Already covered by `retries transient 503 segment errors up to maxFetchAttempts and succeeds`; keep passing with streaming path.
3. `closes cleanly without throwing if upstream aborts mid-stream on cache miss`:
   - Upstream writes `Content-Length: 1000`, sends `'PARTIAL'`, flushes, then destroys the socket (`detachSocket` + `destroy()`).
   - Client requests `/seg/0/0.ts`; assert proxy does not crash and subsequent requests to the proxy still return `200`.

- [ ] **Step 2: Run the new tests to verify they fail**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL (progressive chunk test times out waiting for `'CHUNK1-'` before `allowSecondChunk` completes because `_serveSegment` currently buffers the full segment first).

- [ ] **Step 3: Implement `_streamSegmentOnMiss` in `lib/features/player/data/local_hls_prefetch_proxy.dart`**

- In `_serveSegment`, in the `else` branch (neither in `_cache` nor in `_inFlight`): call `_prefetchUpcoming(variantIdx, segIdx)` immediately, then `await _streamSegmentOnMiss(request, segmentUri); return;`.
- In `_streamSegmentOnMiss`:
  - Loop `attempt = 1..maxFetchAttempts`.
  - Send GET with `_headers` and `10s`/`15s` timeouts.
  - On `404`/`410`, drain and return `502` immediately without retrying.
  - On non-2xx or pre-header exception, retry with exponential backoff (`retryBaseDelay * (1 << (attempt - 1))`).
  - On `2xx`: set `statusCode = 200`, `Content-Type = _resolveSegmentContentType(res.headers.contentType)`, `Accept-Ranges = none`, forward `contentLength` only if `res.contentLength >= 0`, set `bufferOutput = false` on `request.response`, and pipe chunks from `res` to `request.response` (with 15s idle read timeout per chunk). Once headers/first chunk are sent, if an error occurs mid-stream, abort/close `request.response` without retrying or mutating headers.

- [ ] **Step 4: Run tests to verify all pass**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "perf(player): stream cache-miss HLS segments progressively to ExoPlayer"
```

---

### Task 3: Re-enable `LocalHlsPrefetchProxy` for Gnula and Wire High-Quality Prefetch Settings

**Files:**
- Modify: `lib/features/player/presentation/controllers/player_controller.dart:38-57`
- Modify: `lib/features/player/presentation/screens/player_screen.dart:221-227`
- Test: `test/features/player/player_controller_test.dart`

**Interfaces:**
- Consumes: `LocalHlsPrefetchProxy(preferMaxQuality: true, prefetchAhead: 4, maxCachedSegments: 20, maxCacheBytes: 48 * 1024 * 1024)` from Task 1.
- Produces: `bool shouldUseLocalHlsProxy({required String url, StreamSource? source, String? provider})` returning `true` for valid HTTP(S) HLS URLs including `gnula` and `directSegments: true`.

- [ ] **Step 1: Update unit tests in `test/features/player/player_controller_test.dart`**

Update the `shouldUseLocalHlsProxy` group so it asserts:
- returns `true` for `gnula` provider (both direct CDN and MinIO cached `?path=...`).
- returns `true` when `StreamSource.directSegments` is `true` or URL contains `directSegments=true`.
- returns `true` for non-gnula providers (`megadede`, `null`).
- returns `false` for empty or non-HTTP(S) URLs (e.g., `''`, `'file:///local.m3u8'`).

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/player/player_controller_test.dart`
Expected: FAIL (`shouldUseLocalHlsProxy` currently returns `false` for `gnula` and `directSegments: true`).

- [ ] **Step 3: Update `shouldUseLocalHlsProxy` and `PlayerScreen._initVideo`**

- In `lib/features/player/presentation/controllers/player_controller.dart`: update `shouldUseLocalHlsProxy` to parse `url` and return `uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty`.
- In `lib/features/player/presentation/screens/player_screen.dart`: instantiate:
  ```dart
  final proxy = LocalHlsPrefetchProxy(
    preferMaxQuality: true,
    prefetchAhead: 4,
    maxCachedSegments: 20,
    maxCacheBytes: 48 * 1024 * 1024,
  );
  ```

- [ ] **Step 4: Run player tests to verify all pass**

Run: `flutter test test/features/player/`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/presentation/controllers/player_controller.dart lib/features/player/presentation/screens/player_screen.dart test/features/player/player_controller_test.dart
git commit -m "feat(player): enable upgraded LocalHlsPrefetchProxy for Gnula and direct-segment streams"
```

---

### Task 4: Full Verification, Release APK Build, and Live Xiaomi TV Audio + Smoothness Check

**Files:**
- Verify only (no code changes expected unless live TV logcat reveals an audio/manifest edge case in `LocalHlsPrefetchProxy`).

- [ ] **Step 1: Run full unit/widget test suite and static analysis**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` and all tests PASS.

- [ ] **Step 2: Build release APK**

Run: `flutter build apk --release`
Expected: `Built build\app\outputs\flutter-apk\app-release.apk`.

- [ ] **Step 3: Install release APK on connected Xiaomi TV via ADB**

Run: `adb -s 192.168.1.84:37899 install -r build/app/outputs/flutter-apk/app-release.apk`
Expected: `Success`.

- [ ] **Step 4: Verify Gnula playback, audio, and smoothness via `adb logcat`**

- Launch app on TV, play a Gnula title, and capture filtered logcat:
  `adb -s 192.168.1.84:37899 logcat -d | Select-String -Pattern "ExoPlayer|AudioTrack|c2\.android\.aac|127\.0\.0\.1|PlaybackException"`
- Confirm:
  1. ExoPlayer loads from `127.0.0.1` (`LocalHlsPrefetchProxy`),
  2. Audio decoder (`c2.android.aac.decoder` / `AudioTrack`) initializes and outputs audio cleanly,
  3. No `PlaybackException` and smooth segment transitions at high quality.
- If logcat shows Gnula still failing audio through the proxy, capture the exact manifest/headers and fix the root cause in `LocalHlsPrefetchProxy` before completing.
