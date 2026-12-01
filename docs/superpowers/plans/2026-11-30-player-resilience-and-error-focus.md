# Player HLS Resilience & Error Focus Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Eliminate intermittent and fast-forward HLS playback interruptions while preserving ABR quality step-down, and fix D-pad focus and resume position on the player error overlay.

**Architecture:** `LocalHlsPrefetchProxy` is upgraded from single-variant collapse to multi-variant master playlist rewriting (highest quality first for ABR), bounded retry-backed fetches (`maxFetchAttempts: 4`), and abortable prefetches (`prefetchAhead: 2`) on seeks. `PlayerScreen` adds visual seek debouncing (~250ms), a pure `PlaybackRecoveryPolicy` state machine that attempts direct/re-resolved/fallback recovery from the last known timestamp before surfacing errors, and explicit `FocusNode` handoff to `PlayerErrorOverlay`.

**Tech Stack:** Flutter, Dart `dart:io` `HttpServer`/`HttpClient`, `video_player` (ExoPlayer), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-11-30-player-resilience-and-error-focus-design.md`

## Global Constraints

- Platform: Flutter on Android TV / Google TV (`video_player` ^2.9.5 / ExoPlayer).
- Preserve custom HTTP headers (`Referer`, etc.) on all upstream requests.
- Preserve `#EXT-X-MEDIA:TYPE=AUDIO.*URI="` bypass (proxy returns `null`) and direct non-HLS (MP4) playback.
- Never lose playback position on automatic recovery or manual Retry.
- Keep existing unit tests in `test/features/player/` passing.

## Review Focus

- **Separate audio master playlist (`#EXT-X-MEDIA:TYPE=AUDIO` with `URI=`):** Proxy must return `null` so ExoPlayer plays directly with audio intact (pinned in Task 1).
- **Permanent 404/410 segment failure:** Proxy must fail fast without burning retry backoff delays (pinned in Task 1).
- **Large seek jumping far ahead while slow prefetches are in flight:** Proxy must abort stale in-flight prefetches outside the active window and serve the new target segment without stalling (pinned in Task 1).
- **Error overlay mounted inside an already-focused parent `Focus(autofocus: true)`:** `Reintentar` must still take primary focus automatically, D-pad Right/Left must move between `Reintentar` and `Volver`, and Select must invoke the focused button's callback (pinned in Task 2).
- **Repeated runtime errors minutes apart vs immediate cascading failure:** `PlaybackRecoveryPolicy` must stop and give up on immediate cascading failures (no infinite loop), yet reset its recovery budget once playback has stably progressed so a later hiccup can recover again (pinned in Task 3).

---

### Task 1: Multi-Variant ABR, Retries, and Abortable Prefetch in `LocalHlsPrefetchProxy`

**Files:**
- Modify: `lib/features/player/data/local_hls_prefetch_proxy.dart`
- Test: `test/features/player/local_hls_prefetch_proxy_test.dart`

**Interfaces:**
- Consumes: none (standalone `dart:io` class).
- Produces:
  - `LocalHlsPrefetchProxy({bool preferMaxQuality = true, int prefetchAhead = 2, int maxCachedSegments = 10, int maxFetchAttempts = 4, Duration retryBaseDelay = const Duration(milliseconds: 250)})`
  - `Future<Uri?> start({required Uri manifestUri, Map<String, String> headers = const {}})` — returns `http://127.0.0.1:<port>/master.m3u8` for multi-variant masters, `http://127.0.0.1:<port>/playlist.m3u8` for direct media playlists, or `null` if separate-audio master / non-HLS / unreachable.
  - `static Uri? pickBestVariantUri(String masterPlaylist, Uri baseUri, {bool preferMaxQuality = true})` — retained for backwards compatibility.

- [ ] **Step 1: Write failing tests for multi-variant ABR, retries, fast-fail 404, separate-audio bypass, and abortable prefetch on seek**

In `test/features/player/local_hls_prefetch_proxy_test.dart`, update the existing proxy test and add targeted tests asserting:
```dart
test('rewrites master playlist with all variants sorted highest quality first and serves segments on demand', () async {
  // Upstream serves /master.m3u8 with 720p (1000000) then 1080p (4500000),
  // /1080p.m3u8 with /seg0.ts../seg3.ts, and /720p.m3u8 with /low0.ts.
  // proxy = LocalHlsPrefetchProxy(prefetchAhead: 2, retryBaseDelay: Duration(milliseconds: 10));
  // localUri ends with /master.m3u8
  // Master body lists /variant?v=0 (1080p) before /variant?v=1 (720p).
  // Fetching /variant?v=0 returns rewritten segments /seg?v=0&i=0 .. /seg?v=0&i=3.
  // Fetching /seg?v=0&i=0 prefetches /seg1.ts and /seg2.ts (hitCounts == 1) and does NOT prefetch /seg3.ts yet.
  // Fetching /seg?v=0&i=1 serves from cache (hitCounts['/seg1.ts'] stays 1).
});

test('retries transient 502/503 segment errors up to maxFetchAttempts and succeeds', () async {
  // Upstream returns 503 twice for /seg0.ts, then 200 'OK-SEG0'.
  // Proxy returns 200 'OK-SEG0' and hitCounts['/seg0.ts'] == 3.
});

test('fails fast on 404 segment without retrying', () async {
  // Upstream returns 404 for /seg0.ts.
  // Proxy returns 502 and hitCounts['/seg0.ts'] == 1.
});

test('returns null for master playlist with separate URI audio track', () async {
  // Master contains #EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="ES",URI="audio.m3u8".
  // proxy.start(...) returns null.
});

test('aborts stale in-flight prefetches when seeking far ahead', () async {
  // Upstream delays /seg1.ts and /seg2.ts by 5 seconds, serves /seg0.ts and /seg10.ts immediately.
  // Client fetches /seg?v=0&i=0 (triggers slow prefetches for 1 and 2), waits 30ms, then fetches /seg?v=0&i=10.
  // /seg?v=0&i=10 completes in < 500ms with 'DATA:/seg10.ts' and stale prefetches are cleared/aborted.
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: FAIL (constructor missing `maxFetchAttempts`/`retryBaseDelay`, master playlist collapsed to `/playlist.m3u8`, no retries).

- [ ] **Step 3: Upgrade `LocalHlsPrefetchProxy` in `lib/features/player/data/local_hls_prefetch_proxy.dart`**

Implement:
- Constructor parameters: `preferMaxQuality = true`, `prefetchAhead = 2`, `maxCachedSegments = 10`, `maxFetchAttempts = 4`, `retryBaseDelay = const Duration(milliseconds: 250)`.
- `start()` fetches `manifestUri`:
  - If `#EXT-X-MEDIA:.*TYPE=AUDIO.*URI="` matches -> return `null`.
  - If `#EXT-X-STREAM-INF` is present -> parse all variants, sort by `(height desc, bandwidth desc)` when `preferMaxQuality` is true, store `_variantUris`, rewrite master playlist with `/variant?v=<v>`, and return `/master.m3u8`.
  - Otherwise (direct media playlist) -> store single variant `v = 0`, rewrite to `/seg?v=0&i=<idx>`, pre-warm first `prefetchAhead` segments, and return `/playlist.m3u8`.
- Route `/variant?v=<v>`: fetch and cache the rewritten media playlist for variant `v` (using `_fetchBytes` with retries), rewriting segment URIs to `/seg?v=<v>&i=<idx>` and `#EXT-X-KEY`/`#EXT-X-MAP` URIs to `/raw?u=...`.
- Route `/seg?v=<v>&i=<idx>` (also accepting legacy `/seg?i=<idx>` defaulting `v = 0`):
  - Track `_activeVariant` and `_activeSegmentIdx` and increment `_seekGeneration` when switching variant or jumping outside `[activeIdx, activeIdx + prefetchAhead + 1]`.
  - Abort any in-flight prefetch `HttpClientRequest` whose `(v, idx)` is outside the new window `[idx, idx + prefetchAhead]`.
  - Serve from cache (`(v, idx)` key), or await in-flight prefetch, or fetch directly with `_fetchBytes(..., isPrefetch: false)`.
  - Trigger `_prefetchUpcoming(v, idx)` for `1..prefetchAhead`.
- `_fetchBytes(Uri uri, {bool isPrefetch = false, _PrefetchToken? token})`:
  - Up to `maxFetchAttempts` attempts (1 attempt for background prefetches is acceptable or up to 2; active segment requests use full `maxFetchAttempts = 4`).
  - Backoff delay: `retryBaseDelay * (1 << (attempt - 1))` capped reasonably.
  - Do not retry on `404` or `410` (return `null` immediately).
  - Track the active `HttpClientRequest` on `token` so `token.abort()` calls `request.abort()` cleanly.
  - Set `connectionTimeout = Duration(seconds: 10)` and per-response read timeout (`Duration(seconds: 15)`).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/player/local_hls_prefetch_proxy_test.dart`
Expected: PASS (all tests green).

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/data/local_hls_prefetch_proxy.dart test/features/player/local_hls_prefetch_proxy_test.dart
git commit -m "feat(player): support multi-variant ABR, retries, and abortable prefetch in HLS proxy"
```

---

### Task 2: Explicit Focus and D-Pad Navigation in `PlayerErrorOverlay`

**Files:**
- Modify: `lib/features/player/presentation/widgets/player_error_overlay.dart`
- Create: `test/features/player/player_error_overlay_test.dart`

**Interfaces:**
- Consumes: `TvFocusable` from `lib/core/widgets/focus/tv_focusable.dart`.
- Produces:
  - `PlayerErrorOverlay({super.key, required String message, required VoidCallback onRetry, required VoidCallback onBack, FocusNode? retryFocusNode, FocusNode? backFocusNode})`

- [ ] **Step 1: Write failing widget tests for `PlayerErrorOverlay` focus takeover and D-pad navigation**

Create `test/features/player/player_error_overlay_test.dart` with tests:
```dart
testWidgets('requests focus on Reintentar even when parent Focus already holds focus', (tester) async {
  // Mount a parent Focus(autofocus: true) that initially shows a SizedBox, then flips state to mount PlayerErrorOverlay.
  // Verify retryFocusNode.hasPrimaryFocus is true after pumpAndSettle.
  // Send LogicalKeyboardKey.select -> verify onRetry called once.
});

testWidgets('navigates between Reintentar and Volver with arrowRight/arrowLeft and activates Volver', (tester) async {
  // Mount PlayerErrorOverlay with retryFocusNode and backFocusNode.
  // Send arrowRight -> backFocusNode.hasPrimaryFocus is true.
  // Send select -> onBack called once.
  // Send arrowLeft -> retryFocusNode.hasPrimaryFocus is true.
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/player/player_error_overlay_test.dart`
Expected: FAIL (`retryFocusNode` / `backFocusNode` parameters do not exist yet).

- [ ] **Step 3: Convert `PlayerErrorOverlay` to `StatefulWidget` with explicit focus management**

In `lib/features/player/presentation/widgets/player_error_overlay.dart`:
- Accept optional `retryFocusNode` and `backFocusNode`; create owned fallbacks if omitted and dispose only owned ones.
- In `initState()`, schedule `WidgetsBinding.instance.addPostFrameCallback` to call `_retryFocusNode.requestFocus()` if mounted and `canRequestFocus`.
- Wrap the button row in a `Focus(canRequestFocus: false, skipTraversal: true, onKeyEvent: ...)` that explicitly moves focus between `_retryFocusNode` and `_backFocusNode` on `arrowRight` / `arrowLeft` `KeyDownEvent`.
- Pass `_retryFocusNode` to the `Reintentar` `TvFocusable` and `_backFocusNode` to the `Volver` `TvFocusable`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/player/player_error_overlay_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/player/presentation/widgets/player_error_overlay.dart test/features/player/player_error_overlay_test.dart
git commit -m "fix(player): guarantee D-pad focus and navigation on PlayerErrorOverlay"
```

---

### Task 3: `PlaybackRecoveryPolicy`, Debounced Seek, and `PlayerScreen` Integration

**Files:**
- Create: `lib/features/player/presentation/controllers/playback_recovery_policy.dart`
- Modify: `lib/features/player/presentation/screens/player_screen.dart`
- Create: `test/features/player/playback_recovery_policy_test.dart`

**Interfaces:**
- Consumes:
  - `LocalHlsPrefetchProxy` from Task 1 (`prefetchAhead: 2`).
  - `PlayerErrorOverlay` from Task 2 (`retryFocusNode`).
- Produces:
  - `enum PlaybackRecoveryAction { retryDirectWithoutProxy, reResolveSession, switchToFallback, giveUp }`
  - `class PlaybackRecoveryPolicy` with:
    - `double lastKnownPositionSeconds`
    - `void recordProgress(double positionSeconds)` (updates `lastKnownPositionSeconds` and resets recovery attempts once position advances by `>= 5.0` seconds after a recovery)
    - `PlaybackRecoveryAction nextAction({required bool usingProxy, required bool hasDistinctFallback, required bool usingFallback})`
    - `void reset()`

- [ ] **Step 1: Write failing unit tests for `PlaybackRecoveryPolicy`**

Create `test/features/player/playback_recovery_policy_test.dart` testing:
```dart
test('walks recovery ladder in order: direct without proxy -> re-resolve -> fallback -> giveUp', () {
  final policy = PlaybackRecoveryPolicy();
  policy.recordProgress(120.0);
  expect(policy.nextAction(usingProxy: true, hasDistinctFallback: true, usingFallback: false), PlaybackRecoveryAction.retryDirectWithoutProxy);
  expect(policy.nextAction(usingProxy: false, hasDistinctFallback: true, usingFallback: false), PlaybackRecoveryAction.reResolveSession);
  expect(policy.nextAction(usingProxy: false, hasDistinctFallback: true, usingFallback: false), PlaybackRecoveryAction.switchToFallback);
  expect(policy.nextAction(usingProxy: false, hasDistinctFallback: true, usingFallback: true), PlaybackRecoveryAction.giveUp);
});

test('skips fallback when none exists and gives up without looping', () {
  // usingProxy: false, hasDistinctFallback: false -> reResolveSession -> giveUp.
});

test('resets recovery budget after playback stably progresses 5+ seconds', () {
  // Record 100s -> trigger retryDirectWithoutProxy -> record 106s -> next error can retryDirectWithoutProxy again.
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/player/playback_recovery_policy_test.dart`
Expected: FAIL (file does not exist).

- [ ] **Step 3: Implement `PlaybackRecoveryPolicy` in `lib/features/player/presentation/controllers/playback_recovery_policy.dart`**

Implement the state machine with flags `_triedDirect`, `_triedReResolve`, `_triedFallback`, `_lastRecoveryPosition`, and `stableProgressResetSeconds = 5.0`.

- [ ] **Step 4: Run `PlaybackRecoveryPolicy` tests to verify they pass**

Run: `flutter test test/features/player/playback_recovery_policy_test.dart`
Expected: PASS.

- [ ] **Step 5: Integrate `PlaybackRecoveryPolicy`, debounced seek, and error focus into `PlayerScreen`**

In `lib/features/player/presentation/screens/player_screen.dart`:
- Add `final FocusNode _retryFocusNode = FocusNode(debugLabel: 'player_retry_btn');` (dispose in `dispose()`).
- Add `final PlaybackRecoveryPolicy _recoveryPolicy = PlaybackRecoveryPolicy();` and `Timer? _seekDebounceTimer; Duration? _pendingSeekTarget;` (cancel timer in `dispose()` and `_releaseCurrentController()`).
- Update `LocalHlsPrefetchProxy` instantiation in `_initVideo` to `prefetchAhead: 2`.
- In `_onVideoTick()`: when `controller.value.isInitialized && !controller.value.hasError`, call `_recoveryPolicy.recordProgress(pos)`.
- In `_seekBy(int deltaSeconds)`: accumulate `_pendingSeekTarget` relative to `_pendingSeekTarget ?? controller.value.position`, clamp to `[0, duration]`, call `setState(() {})` + `_revealControls()`, and schedule `_seekDebounceTimer` (250ms) to execute `controller.seekTo(target)` and clear `_pendingSeekTarget`. Display `(_pendingSeekTarget?.inMilliseconds ?? controller.value.position.inMilliseconds) / 1000.0` in `PlayerControlsOverlay`.
- In `_handleRuntimeError()`:
  - Determine `action = _recoveryPolicy.nextAction(usingProxy: _hlsProxy != null, hasDistinctFallback: ..., usingFallback: _usingFallback)`.
  - `resumeAt = _recoveryPolicy.lastKnownPositionSeconds`.
  - Switch on `action`:
    - `retryDirectWithoutProxy`: set `_loading = true`, call `_initVideo(activeUrl, headers, startSeconds: resumeAt, allowPrefetchProxy: false)`.
    - `reResolveSession`: call `_loadSession((_activeRequest ?? widget.request).copyWith(startTime: resumeAt), needsHydration: false, resetRecovery: false)`.
    - `switchToFallback`: call `_switchToFallback(startSeconds: resumeAt)`.
    - `giveUp`: set `_error = 'Se interrumpió la reproducción del video.'` and request focus on `_retryFocusNode` in a post-frame callback.
  - Ensure any exception during a recovery step cleanly falls through to the next step (or `giveUp`), never leaving `_loading = true` or `_handlingPlaybackError = true` stuck.
- In `_handleKey()`: when `_error != null`, if `_rootFocusNode.hasPrimaryFocus` and the user presses any arrow or select key, call `_retryFocusNode.requestFocus()` and return `KeyEventResult.handled`; otherwise return `KeyEventResult.ignored`.
- In `build()`: pass `retryFocusNode: _retryFocusNode` to `PlayerErrorOverlay`, and have `onRetry` call `_loadSession((_activeRequest ?? widget.request).copyWith(startTime: _recoveryPolicy.lastKnownPositionSeconds), needsHydration: widget.needsHydration)` (resetting `_recoveryPolicy`).

- [ ] **Step 6: Run full test suite and static analysis**

Run: `flutter test` and `flutter analyze`
Expected: All tests PASS, 0 analyzer errors.

- [ ] **Step 7: Commit**

```bash
git add lib/features/player/presentation/controllers/playback_recovery_policy.dart lib/features/player/presentation/screens/player_screen.dart test/features/player/playback_recovery_policy_test.dart
git commit -m "feat(player): add seek debounce, runtime recovery ladder, and error overlay focus"
```
