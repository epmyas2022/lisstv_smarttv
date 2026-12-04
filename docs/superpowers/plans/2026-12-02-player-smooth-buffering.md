# Player Smooth Buffering Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate frequent playback stalls on high-quality HLS streams across all providers by adding prioritized adaptive-concurrency prefetching, faster stall timeouts, backward-seek retention, and a startup/rebuffer cushion while keeping maximum quality.

**Architecture:** `LocalHlsPrefetchProxy` replaces its unbounded parallel prefetch fan-out with a priority-ordered queue (`N+1` first) capped at `1..3` adaptive concurrent downloads, faster connect/header/chunk timeouts, `#EXTINF` duration tracking, and a `waitForBufferCushion` future. `PlayerScreen` uses a pure-Dart `BufferCushionPolicy` plus `waitForBufferCushion` to build a bounded startup cushion before `play()` and apply rebuffer hysteresis when a slow host drains the buffer, showing clear Spanish status copy.

**Tech Stack:** Flutter, Dart `dart:io` (`HttpServer`/`HttpClient`), `video_player` (Media3/ExoPlayer), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-12-02-player-smooth-buffering-design.md`

## Global Constraints

- Platform: Flutter on Android TV / Google TV (`video_player` 2.9.5 / Media3).
- Preserve `preferMaxQuality: true` (no 720p cap or automatic resolution downgrade).
- Preserve `_hasSeparateAudioTrack` delegation to ExoPlayer and upstream `Content-Type` / `.ts` route handling so Gnula audio never regresses.
- Keep RAM cache bounded to `80 MB` (`80 * 1024 * 1024` bytes) and `maxCachedSegments = 28` to prevent Android TV OOM.
- Never block playback indefinitely waiting for buffer: always enforce bounded `maxWait` (`7s` startup, `6s` rebuffer).
- Final device verification must build and install the release APK (`flutter build apk --release`) via ADB.

## Review Focus

1. **End-of-playlist shorter than `minSegments`:** When fewer than `minSegments` remain in the playlist, `waitForBufferCushion` clamps its target to the remaining segments and resolves immediately once they are cached instead of waiting `maxWait`. (Pinned in Task 2.)
2. **User pauses or exits during startup/rebuffer cushion:** If the user presses Pause or Back while waiting for buffer cushion, the player must never call `play()` when the cushion wait completes. (Pinned in Task 3.)
3. **Seek forward/backward while prefetches are queued or in flight:** Seeking to a distant segment aborts stale in-flight fetches, resets the pending queue, and immediately prioritizes `newIdx + 1` without leaking concurrency slots. (Pinned in Task 1.)
4. **Mid-segment TCP hang (chunk stall):** If upstream sends headers and one chunk then stalls, `chunkStallTimeout` (`6s` default, configurable for fast tests) aborts and retries promptly instead of hanging 15s. (Pinned in Task 1.)
5. **10-second rewind hits cache:** Serving a cached segment keeps it in `_cache` until evicted by `segIdx - keepBehindSegments` (`2`) or memory caps, so rewinding 1–2 segments does not re-fetch upstream. (Pinned in Task 1.)

---

### Task 1: Prioritized Prefetch Queue, Adaptive Concurrency, Faster Stall Timeouts, and Backward Retention

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Consumes: Existing `LocalHlsPrefetchProxy` HTTP server, `_cache`, `_inFlight`, `_fetchResource`, `_streamSegmentOnMiss`.
- Produces:
  - Updated `LocalHlsPrefetchProxy` constructor with optional parameters:
    - `int prefetchAhead = 10`
    - `int maxCachedSegments = 28`
    - `int maxCacheBytes = 80 * 1024 * 1024`
    - `int maxConcurrentPrefetches = 3`
    - `int keepBehindSegments = 2`
    - `Duration connectionTimeout = const Duration(seconds: 6)`
    - `Duration responseHeaderTimeout = const Duration(seconds: 8)`
    - `Duration chunkStallTimeout = const Duration(seconds: 6)`
  - `int get effectiveConcurrency` (current adaptive concurrency limit, `1..maxConcurrentPrefetches`).

- [ ] **Step 1: Write failing tests in `test/features/player/local_hls_prefetch_proxy_test.dart`**

Add tests covering:
1. `limits concurrent prefetches to maxConcurrentPrefetches and prioritizes N+1 first`: upstream tracks peak simultaneous in-flight segment requests and arrival order; with `prefetchAhead: 8, maxConcurrentPrefetches: 2`, peak concurrent upstream requests `<= 2` and `/seg1.ts` is requested before `/seg4.ts`..`/seg8.ts`.
2. `keeps keepBehindSegments in cache after serving so rewind does not re-fetch`: serve `seg0`, `seg1`, `seg2`, then request `seg1` again; verify `hitCounts['/seg1.ts'] == 1`.
3. `aborts stalled mid-segment chunk after chunkStallTimeout and retries cleanly`: upstream sends headers + partial chunk then hangs on attempt 1, succeeds on attempt 2; with `chunkStallTimeout: Duration(milliseconds: 120)`, segment completes with attempt 2 data in `< 1s`.
4. `seek clears stale queue and prioritizes new target + 1 without leaking concurrency slots`: start prefetching near `seg0`, jump directly to `seg8`, verify stale fetches abort and `seg9` completes promptly.

- [ ] **Step 2: Run new tests to verify they fail**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL (missing constructor parameters `maxConcurrentPrefetches`, `keepBehindSegments`, `chunkStallTimeout` and unbounded parallelism).

- [ ] **Step 3: Implement prioritized queue, adaptive concurrency, timeouts, and backward retention in `lib/features/player/data/local_hls_prefetch_proxy.dart`**

- Add constructor fields with spec defaults (`prefetchAhead = 10`, `maxCachedSegments = 28`, `maxCacheBytes = 80 * 1024 * 1024`, `maxConcurrentPrefetches = 3`, `keepBehindSegments = 2`, `connectionTimeout = 6s`, `responseHeaderTimeout = 8s`, `chunkStallTimeout = 6s`).
- Replace eager fan-out in `_prefetchUpcoming` with a priority-ordered `_prefetchQueue` (`List<_SegmentKey>` sorted by ascending `segmentIdx` from `currentIdx + 1` to `currentIdx + prefetchAhead`) and `_pumpPrefetchQueue()`:
  - Track `_effectiveConcurrency` (starts at `maxConcurrentPrefetches.clamp(1, 3)`).
  - On consecutive fetch failures/timeouts, step `_effectiveConcurrency` down toward `1`; on clean completions, step back up toward `maxConcurrentPrefetches.clamp(1, 3)`.
  - While `currentIdx + 1` is not yet cached, restrict additional background prefetches so `currentIdx + 1` never competes with distant segments (`allowedSlots = isImmediateCached ? _effectiveConcurrency : min(_effectiveConcurrency, 2)`, and if `currentIdx + 1` is actively streaming on miss, pause launching new distant prefetches until it completes).
  - When a prefetch completes (success or failure), invoke `_pumpPrefetchQueue()`.
  - In `_abortStalePrefetches`, also remove stale entries from `_prefetchQueue`.
- In `_serveSegment`:
  - Evict using `_evictOutsideWindow(variantIdx, segIdx - keepBehindSegments)`.
  - On cache hit, read `_cache[key]` **without** removing it (refresh LRU order by re-inserting) so recent segments stay available for rewind.
  - On in-flight hit (`pending != null`), keep caching the completed segment when `pending` finishes if within `maxCacheBytes`.
- Wire `connectionTimeout`, `responseHeaderTimeout`, and `chunkStallTimeout` into `HttpClient.connectionTimeout`, `_fetchResource`, `_readResponseBytes`, and `_streamSegmentOnMiss`.
- Keep `_hasSeparateAudioTrack` and MIME/route logic untouched.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: All existing and new tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "feat(player): add prioritized prefetch queue, adaptive concurrency, and faster stall timeouts"
```

---

### Task 2: `#EXTINF` Duration Parsing, Buffer Health Telemetry, and `waitForBufferCushion`

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Consumes: `_cache`, `_variantSegments`, `_serveSegment`, `_rewriteMediaPlaylist`, `_storeInCache`, `dispose` from Task 1.
- Produces:
  - `int get cachedAheadSegments` (contiguous cached segments starting at `_lastServedSegmentIdx + 1` for `_activeVariantIdx`).
  - `double get cachedAheadSeconds` (sum of `#EXTINF` durations for those contiguous cached segments; defaults to `4.0`s per segment when `#EXTINF` is absent).
  - `Future<void> waitForBufferCushion({int minSegments = 3, double minSeconds = 12.0, Duration maxWait = const Duration(seconds: 7)})`.

- [ ] **Step 1: Write failing tests in `test/features/player/local_hls_prefetch_proxy_test.dart`**

Add tests covering:
1. `tracks cachedAheadSegments and cachedAheadSeconds from #EXTINF durations`: media playlist with `#EXTINF:6.0,` segments; after `seg0` and `seg1` prefetch, `cachedAheadSegments >= 2` and `cachedAheadSeconds >= 12.0`.
2. `waitForBufferCushion resolves early when minSegments and minSeconds are reached`: delayed upstream (`40ms` per segment), `waitForBufferCushion(minSegments: 2, minSeconds: 8.0, maxWait: Duration(seconds: 5))` resolves in `< 1s` with `cachedAheadSegments >= 2`.
3. `waitForBufferCushion respects maxWait cap on very slow host`: upstream delays `2s` per segment, `waitForBufferCushion(minSegments: 3, minSeconds: 12.0, maxWait: Duration(milliseconds: 150))` resolves around `150ms` without hanging.
4. `waitForBufferCushion clamps target at end of playlist`: playlist with only `2` segments (`#EXTINF:4.0,`), requesting `minSegments: 3, minSeconds: 12.0, maxWait: Duration(seconds: 5)` resolves immediately once those `2` segments are cached instead of waiting `5s`.

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL (`cachedAheadSegments`, `cachedAheadSeconds`, `waitForBufferCushion` not defined).

- [ ] **Step 3: Implement `#EXTINF` tracking and `waitForBufferCushion` in `lib/features/player/data/local_hls_prefetch_proxy.dart`**

- In `_rewriteMediaPlaylist`, parse `#EXTINF:([0-9]+(?:\.[0-9]+)?)` lines and store a parallel `List<double>` in `_variantSegmentDurations[variantIdx]` (default `4.0` if missing).
- Track `_activeVariantIdx` (set to `0` on direct playlist load or the requested `variantIdx` on `/variant` and `/seg`) and `_lastServedSegmentIdx` (starts at `-1`, updated in `_serveSegment`).
- Implement `cachedAheadSegments` and `cachedAheadSeconds` by walking `idx = _lastServedSegmentIdx + 1` forward while `_cache.containsKey(_SegmentKey(_activeVariantIdx, idx))`.
- Maintain a list of active buffer waiters (`List<Completer<void>> _cushionWaiters`), notified whenever `_storeInCache`, `_ensureVariantLoaded`, or `dispose` runs.
- In `waitForBufferCushion`:
  - Compute remaining segments `remaining = totalSegments - (_lastServedSegmentIdx + 1)` (if playlist not loaded yet, wait for variant load or `maxWait`).
  - Clamp `targetSegments = min(minSegments, remaining)` and `targetSeconds` to total remaining duration.
  - Check satisfaction: `cachedAheadSegments >= targetSegments && cachedAheadSeconds >= targetSeconds` (or `remaining <= 0` or `_disposed`).
  - If not satisfied, await a waiter completer raced against `Timer(maxWait, ...)` and clean up both on completion.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: All tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "feat(player): expose HLS buffer telemetry and waitForBufferCushion"
```

---

### Task 3: Startup Buffer Cushion, Rebuffer Hysteresis, and Buffering Status UI

**Files:**
- Create: `lib/features/player/presentation/controllers/buffer_cushion_policy.dart`
- Modify: `lib/features/player/presentation/screens/player_screen.dart:45-65,221-268,308-328,528-545,808-835`
- Test: `test/features/player/buffer_cushion_policy_test.dart`

**Interfaces:**
- Consumes: `LocalHlsPrefetchProxy.cachedAheadSegments` and `LocalHlsPrefetchProxy.waitForBufferCushion(...)` from Task 2.
- Produces:
  - `BufferCushionPolicy` class in `lib/features/player/presentation/controllers/buffer_cushion_policy.dart` with:
    - `static const startupMinSegments = 3`, `startupMinSeconds = 12.0`, `startupMaxWait = Duration(seconds: 7)`
    - `static const rebufferMinSegments = 2`, `rebufferMinSeconds = 8.0`, `rebufferMaxWait = Duration(seconds: 6)`
    - `final Duration sustainedBufferingThreshold` (default `Duration(milliseconds: 1500)`)
    - `final Duration rebufferCooldown` (default `Duration(seconds: 8)`)
    - `bool evaluateTick({required bool isPlaying, required bool isBuffering, required bool userPaused, required bool isCushioning, required int cachedAheadSegments, required DateTime now})`
    - `void markRebufferCompleted(DateTime now)`
    - `void reset()`

- [ ] **Step 1: Write failing unit tests in `test/features/player/buffer_cushion_policy_test.dart`**

Add tests covering:
1. `does not trigger before sustainedBufferingThreshold (1.5s) elapses`: returns `false` at `t=0` and `t=1.2s`, returns `true` at `t=1.6s` when `isPlaying: true, isBuffering: true, cachedAheadSegments: 0`.
2. `does not trigger when cachedAheadSegments >= 1`: returns `false` even after `2s` of buffering if proxy already has segments ready.
3. `does not trigger when userPaused is true or already cushioning`: returns `false`.
4. `enforces rebufferCooldown after markRebufferCompleted`: returns `false` within `8s` of completion, then `true` once cooldown expires.
5. `resets buffering timer when isBuffering turns false`: brief `< 1.5s` buffering spikes do not accumulate across ticks.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/features/player/buffer_cushion_policy_test.dart`
Expected: FAIL (file `buffer_cushion_policy.dart` does not exist).

- [ ] **Step 3: Implement `BufferCushionPolicy` in `lib/features/player/presentation/controllers/buffer_cushion_policy.dart`**

Implement the pure-Dart state machine with the exact constants and methods above.

- [ ] **Step 4: Run policy unit tests**

Run: `flutter test test/features/player/buffer_cushion_policy_test.dart`
Expected: All tests PASS.

- [ ] **Step 5: Wire startup cushion, rebuffer hysteresis, and Spanish status copy into `lib/features/player/presentation/screens/player_screen.dart`**

- Add state fields: `final BufferCushionPolicy _bufferPolicy = BufferCushionPolicy();`, `bool _userPaused = false;`, `bool _isCushioning = false;`, `String? _bufferingMessage;`.
- Reset `_bufferPolicy.reset()`, `_userPaused = false`, `_isCushioning = false`, `_bufferingMessage = null` in `_loadSession` and `_releaseCurrentController`.
- Update `LocalHlsPrefetchProxy(...)` instantiation in `_initVideo` to use spec defaults (`prefetchAhead: 10, maxCachedSegments: 28, maxCacheBytes: 80 * 1024 * 1024, maxConcurrentPrefetches: 3`).
- In `_initVideo`, after `controller.initialize()` (and optional `seekTo`), before `controller.play()`:
  - If `_hlsProxy != null`: set `_isCushioning = true`, `_bufferingMessage = 'Preparando reproducción fluida...'`, await `_hlsProxy!.waitForBufferCushion(minSegments: BufferCushionPolicy.startupMinSegments, minSeconds: BufferCushionPolicy.startupMinSeconds, maxWait: BufferCushionPolicy.startupMaxWait)`.
  - Clear `_isCushioning` and `_bufferingMessage`. If `!mounted || _exiting || _userPaused || _videoController != controller`, return without calling `play()`.
- In `_onVideoTick`:
  - If `_hlsProxy != null && !_loading && !_handlingPlaybackError`, call `_bufferPolicy.evaluateTick(...)`.
  - When it returns `true`, invoke `_runRebufferHysteresis(controller)`:
    - Set `_isCushioning = true`, `_bufferingMessage = 'Cargando buffer...'`, pause `controller`.
    - Await `_hlsProxy!.waitForBufferCushion(minSegments: BufferCushionPolicy.rebufferMinSegments, minSeconds: BufferCushionPolicy.rebufferMinSeconds, maxWait: BufferCushionPolicy.rebufferMaxWait)`.
    - Call `_bufferPolicy.markRebufferCompleted(DateTime.now())`, clear `_isCushioning` and `_bufferingMessage`.
    - Resume `controller.play()` ONLY if `mounted && !_exiting && !_userPaused && _videoController == controller`.
- In `_togglePlay`: set `_userPaused = true` when pausing and `_userPaused = false` when playing.
- In `build`: render `_bufferingMessage ?? 'Cargando reproducción...'` in the loading view, and when `_isCushioning && initialized` show a clean semi-transparent centered spinner + `_bufferingMessage` overlay over the video frame.

- [ ] **Step 6: Run player tests and analyzer**

Run: `flutter test test/features/player/` and `flutter analyze lib/features/player/`
Expected: All tests PASS and zero analyzer errors.

- [ ] **Step 7: Commit**

```bash
git add lib/features/player/presentation/controllers/buffer_cushion_policy.dart lib/features/player/presentation/screens/player_screen.dart test/features/player/buffer_cushion_policy_test.dart
git commit -m "feat(player): add startup buffer cushion and rebuffer hysteresis"
```

---

### Task 4: Full Suite Verification, Release APK Build, and Live ADB Validation

**Files:**
- None (verification and deployment task)

- [ ] **Step 1: Run the complete test suite**

Run: `flutter test`
Expected: All tests PASS.

- [ ] **Step 2: Build release APK**

Run: `flutter build apk --release`
Expected: `√ Built build\app\outputs\flutter-apk\app-release.apk`.

- [ ] **Step 3: Install and launch on connected Android TV via ADB**

Run:
```powershell
adb connect 192.168.1.13:37349
adb -s 192.168.1.13:37349 install -r build\app\outputs\flutter-apk\app-release.apk
adb -s 192.168.1.13:37349 shell am start -n site.isaacdev.lisstv.tv/.MainActivity
```
Expected: `Success` and `Starting: Intent { cmp=site.isaacdev.lisstv.tv/.MainActivity }`.
