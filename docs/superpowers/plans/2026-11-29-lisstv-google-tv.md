# Liss TV Google TV Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the native Flutter Smart TV application for Liss TV targeting Google TV / Android TV with visual parity to the web platform, D-pad remote UX, Media3/ExoPlayer playback, PocketBase sync, and native Google TV *Watch Next* + deep-link integration.

**Architecture:** Feature-first Clean Architecture in Flutter (`app/`, `core/`, `platform/`, `features/`) strictly following SOLID principles and small single-responsibility widgets, backed by `flutter_riverpod` for dependency injection/state, `go_router` for routing/deep links, `dio` + `pocketbase` for API v1 & user sync, `video_player` (Media3 ExoPlayer) for hardware-accelerated playback, and a decoupled `TvLauncherBridge` interface implemented in Kotlin via `androidx.tvprovider`.

**Tech Stack:** Flutter (Dart SDK `^3.14.0`), `flutter_riverpod`, `go_router`, `dio`, `pocketbase`, `video_player`, `cached_network_image`, `google_fonts`, `shimmer`, `flutter_secure_storage`, `shared_preferences`, `wakelock_plus`, Kotlin + `androidx.tvprovider:tvprovider`.

**Spec:** `docs/superpowers/specs/2026-11-29-lisstv-google-tv-design.md`

## Global Constraints

- Production defaults: `API_BASE_URL = https://lisstv.isaacdev.site`, `POCKETBASE_URL = https://pocketbase.isaacdev.site` (overridable via `--dart-define`).
- No backend (`liss-tv`) or PocketBase schema changes in v1; 100% compatibility with existing `/api/v1/*` and `users.continueWatching` / `users.bookmarks` / `avatars`.
- Exact web visual tokens: background `#090A0C`, surface `#131519`, surface hover `#1C1F26`, border `rgba(255,255,255,0.08)`, brand `#E50914`, brand hover `#F40612`, text `#FFFFFF` / `#9CA3AF` / `#6B7280`, font `Poppins`.
- TV safe overscan margins: `48dp` horizontal, `28dp` vertical.
- Android config: `applicationId = "site.isaacdev.lisstv.tv"`, `minSdk >= 24`, `LEANBACK_LAUNCHER` intent filter, `android:banner` (`320x180dp`), `touchscreen` and `leanback` `required="false"`.
- Official logo source: hexagonal red-bordered `LISS TV` logo (`C:/Users/casti/.gemini/antigravity-cli/brain/e8fbb651-1eee-4765-8966-c9a485654988/.user_uploaded/uploaded_media_1795977630701.png`) used for `ic_launcher`, `tv_banner.png` (`320x180` on `#090A0C`), splash, and in-app `BrandLogo`.
- SOLID & Clean Code: small focused widgets (≤ ~120 lines per widget), explicit DTO → domain mappers, no `dynamic` leaks outside `data/`, controllers and widgets depend only on domain interfaces.

## Review Focus

1. **Expired PocketBase token (`401`) on `/api/v1/*`:** `ApiClient` must attempt at most one `authRefresh()`, retry the original request once with the new token, and on failure clear auth and trigger logout (never infinite loop) — pinned in **Task 2**.
2. **Relative proxy URLs (`/api/image?...`, `/api/video/m3u8?...`):** `UrlResolver.resolve` must prepend `API_BASE_URL` without double slashes, preserve absolute `http/https` URLs, and return empty string safely on null/blank — pinned in **Task 1**.
3. **Provider switch hiding unsupported tabs (`supportsMovies: false` / `supportsSeries: false`):** `TvTopNavbar` hides unsupported tabs and if the active filter becomes unsupported, `HomeScreen` redirects to `Inicio` without losing D-pad focus — pinned in **Task 7**.
4. **Initial seek guard in `PlaybackProgressSync`:** When resuming with `startTime > 20`, a progress tick with `currentTime < 5` before ExoPlayer finishes seeking must NOT overwrite saved progress — pinned in **Task 10**.
5. **Cold-start Watch Next deep link when logged out or removed on web:** Pending `lisstv://play?...` URI is preserved across login and `PlayerController` hydrates from PocketBase `continueWatching` first, falling back to `GET /api/v1/detail` if absent — pinned in **Task 10 & Task 11**.

---

### Task 1: Project Dependencies, Brand Assets, Theme Tokens & Core Utilities

**Files:**
- Modify: `pubspec.yaml`
- Create: `assets/images/logo.png` (copied from user-uploaded official logo)
- Create: `lib/app/config/app_config.dart`
- Create: `lib/app/theme/app_colors.dart`
- Create: `lib/app/theme/app_typography.dart`
- Create: `lib/app/theme/app_theme.dart`
- Create: `lib/core/error/app_failure.dart`
- Create: `lib/core/utils/url_resolver.dart`
- Create: `lib/core/utils/media_formatters.dart`
- Test: `test/core/utils/url_resolver_test.dart`
- Test: `test/core/utils/media_formatters_test.dart`

**Interfaces:**
- Consumes: none.
- Produces:
  - `AppConfig` (`apiBaseUrl`, `pocketBaseUrl`, `tvOverscanHorizontal = 48.0`, `tvOverscanVertical = 28.0`)
  - `AppColors` (`background`, `surface`, `surfaceHover`, `surfaceBorder`, `brand`, `brandHover`, `textPrimary`, `textSecondary`, `textMuted`, `ratingAmber`)
  - `AppTheme.dark()` -> `ThemeData`
  - `sealed class AppFailure` (`AuthFailure`, `NetworkFailure`, `NotFoundFailure`, `StreamUnavailableFailure`, `UnknownFailure`)
  - `UrlResolver.resolve(String? rawUrl, {String baseUrl})` -> `String`
  - `MediaFormatters.cleanTitle(String?)`, `cleanYear(String?)`, `cleanRating(String?)`, `normalizeLink(String)`, `formatTime(double seconds)`, `formatRemaining(double seconds)`

- [ ] **Step 1: Update `pubspec.yaml` and copy official logo asset**

Add dependencies to `pubspec.yaml`: `flutter_riverpod`, `go_router`, `dio`, `pocketbase`, `video_player`, `cached_network_image`, `google_fonts`, `shimmer`, `flutter_secure_storage`, `shared_preferences`, `wakelock_plus`, and dev dependencies `mocktail`. Declare `assets/images/logo.png` under `flutter.assets`. Copy `C:/Users/casti/.gemini/antigravity-cli/brain/e8fbb651-1eee-4765-8966-c9a485654988/.user_uploaded/uploaded_media_1795977630701.png` to `assets/images/logo.png` and run `flutter pub get`.

- [ ] **Step 2: Write failing tests for `UrlResolver` and `MediaFormatters`**

In `test/core/utils/url_resolver_test.dart`:
```dart
test('resolves relative proxy URLs without double slashes', () {
  expect(
    UrlResolver.resolve('/api/image?url=abc', baseUrl: 'https://lisstv.isaacdev.site/'),
    'https://lisstv.isaacdev.site/api/image?url=abc',
  );
});
test('preserves absolute https URLs and returns empty on null/blank', () {
  expect(UrlResolver.resolve('https://img.tmdb.org/a.jpg'), 'https://img.tmdb.org/a.jpg');
  expect(UrlResolver.resolve('   '), '');
  expect(UrlResolver.resolve(null), '');
});
```
In `test/core/utils/media_formatters_test.dart`:
```dart
test('cleans duplicated titles, extracts 4-digit year, strips star, normalizes /player link', () {
  expect(MediaFormatters.cleanTitle('BatmanBatman'), 'Batman');
  expect(MediaFormatters.cleanYear('Estreno 2026 HD'), '2026');
  expect(MediaFormatters.cleanRating('★ 8.4 '), '8.4');
  expect(MediaFormatters.normalizeLink('/pelicula/dune/player/'), '/pelicula/dune');
  expect(MediaFormatters.formatRemaining(3700), '1h 2m restantes');
});
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `flutter test test/core/utils/`
Expected: FAIL (missing files).

- [ ] **Step 4: Implement `AppConfig`, `AppColors`, `AppTypography`, `AppTheme`, `AppFailure`, `UrlResolver`, `MediaFormatters`**

Create each file with the exact signatures in `Interfaces` and exact color/URL constants from Global Constraints.

- [ ] **Step 5: Run tests and analyzer**

Run: `flutter test test/core/utils/ && flutter analyze`
Expected: PASS, 0 analyzer issues.

---

### Task 2: Network Layer (`PocketBaseClient` & `ApiClient` with Single 401 Refresh)

**Files:**
- Create: `lib/core/network/token_storage.dart`
- Create: `lib/core/network/pocketbase_client.dart`
- Create: `lib/core/network/api_client.dart`
- Create: `lib/core/network/network_providers.dart`
- Test: `test/core/network/api_client_test.dart`

**Interfaces:**
- Consumes: `AppConfig`, `AppFailure` (Task 1).
- Produces:
  - `abstract class TokenStorage` (`readAuth()`, `writeAuth(String raw)`, `clear()`) + `SecureTokenStorage`
  - `PocketBaseClient` (`PocketBase get pb`, `String? get token`, `String? get userId`, `bool get isValid`, `Future<void> restoreSession()`, `Future<bool> refreshAuth()`, `Future<void> clearSession()`)
  - `ApiClient` (`Future<Map<String, dynamic>> getJson(String path, {Map<String, dynamic>? query})`, `Future<Map<String, dynamic>> postJson(String path, {required Map<String, dynamic> body})`)
  - Riverpod providers: `pocketBaseClientProvider`, `apiClientProvider`, `sessionExpiredProvider` (callback/stream to trigger logout on failed refresh).

- [ ] **Step 1: Write failing tests for `ApiClient` Bearer injection, error mapping & single-retry 401 refresh**

In `test/core/network/api_client_test.dart` (using a mock `HttpClientAdapter` on Dio):
- `attaches Authorization Bearer header when token is present`
- `maps /api/v1 error payload codes (NOT_FOUND, STREAM_UNAVAILABLE, UPSTREAM_ERROR) to typed AppFailure`
- `retries once after successful authRefresh on 401 and returns 200 payload`
- `does not loop on second 401: clears session and throws AuthFailure`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/core/network/api_client_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `TokenStorage`, `PocketBaseClient`, `ApiClient`, `network_providers.dart`**

`PocketBaseClient` wraps `PocketBase(AppConfig.pocketBaseUrl)` with `AsyncAuthStore` backed by `TokenStorage`. `ApiClient` wraps `Dio` with `baseUrl: AppConfig.apiBaseUrl` and an interceptor that attaches `Authorization: Bearer <token>`, catches `401` once (`requestOptions.extra['retried'] != true`), calls `refreshAuth()`, retries once, or invokes `onSessionExpired` and throws `AuthFailure`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/core/network/api_client_test.dart`
Expected: PASS.

---

### Task 3: Reusable TV Focus, Feedback & Media Widgets

**Files:**
- Create: `lib/core/widgets/focus/tv_focusable.dart`
- Create: `lib/core/widgets/focus/tv_focus_scope.dart`
- Create: `lib/core/widgets/feedback/app_shimmer.dart`
- Create: `lib/core/widgets/feedback/app_error_view.dart`
- Create: `lib/core/widgets/feedback/app_empty_view.dart`
- Create: `lib/core/widgets/media/rating_badge.dart`
- Create: `lib/core/widgets/media/poster_card.dart`
- Create: `lib/core/widgets/media/poster_card_skeleton.dart`
- Create: `lib/core/widgets/layout/brand_logo.dart`
- Test: `test/core/widgets/tv_focusable_test.dart`
- Test: `test/core/widgets/poster_card_test.dart`

**Interfaces:**
- Consumes: `AppColors`, `UrlResolver`, `MediaFormatters` (Task 1).
- Produces:
  - `TvFocusable({required Widget child, VoidCallback? onSelect, VoidCallback? onLongPress, FocusNode? focusNode, bool autofocus = false, double focusScale = 1.05, BorderRadius borderRadius, Color focusBorderColor = AppColors.brand, ValueChanged<bool>? onFocusChange})`
  - `PosterCard({required String title, required String imageUrl, String? year, String? rating, VoidCallback? onSelect, VoidCallback? onSecondaryAction, FocusNode? focusNode})`
  - `BrandLogo({double height = 36})` (renders `assets/images/logo.png`)
  - `AppShimmer`, `AppErrorView`, `AppEmptyView`, `RatingBadge`, `PosterCardSkeleton`

- [ ] **Step 1: Write failing widget tests for `TvFocusable` and `PosterCard`**

In `test/core/widgets/tv_focusable_test.dart`:
- `triggers onSelect on LogicalKeyboardKey.select and LogicalKeyboardKey.enter`
- `triggers onLongPress on LogicalKeyboardKey.contextMenu`
- `updates focus state and invokes onFocusChange when focused`

In `test/core/widgets/poster_card_test.dart`:
- `renders cleaned title, year, and rating badge and invokes onSelect on Enter`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/core/widgets/`
Expected: FAIL.

- [ ] **Step 3: Implement all reusable focus, feedback, media, and brand widgets**

Keep each widget small (≤ 120 lines). `TvFocusable` handles `Select`/`Enter`/`GameButtonA` for `onSelect`, `ContextMenu` and long-press for `onLongPress`, animates scale (`180ms`, `Curves.easeOutCubic`), draws `2.5dp` `#E50914` focus border, and calls `Scrollable.ensureVisible(context, alignment: 0.5)` on focus gain.

- [ ] **Step 4: Run tests and analyzer**

Run: `flutter test test/core/widgets/ && flutter analyze`
Expected: PASS.

---

### Task 4: Auth Feature (Domain, PocketBase Repository, Controller & Login Screen)

**Files:**
- Create: `lib/features/auth/domain/entities/auth_user.dart`
- Create: `lib/features/auth/domain/repositories/auth_repository.dart`
- Create: `lib/features/auth/data/pocketbase_auth_repository.dart`
- Create: `lib/features/auth/presentation/controllers/auth_controller.dart`
- Create: `lib/features/auth/presentation/screens/login_screen.dart`
- Create: `lib/features/auth/presentation/widgets/login_backdrop.dart`
- Create: `lib/features/auth/presentation/widgets/login_card.dart`
- Create: `lib/features/auth/presentation/widgets/tv_text_field.dart`
- Test: `test/features/auth/auth_controller_test.dart`
- Test: `test/features/auth/login_screen_test.dart`

**Interfaces:**
- Consumes: `PocketBaseClient` (Task 2), `AppColors`, `AppFailure` (Task 1), `TvFocusable`, `BrandLogo` (Task 3).
- Produces:
  - `AuthUser({required String id, required String email, required String name, String? avatarUrl})`
  - `abstract class AuthRepository` (`Future<AuthUser?> restoreSession()`, `Future<AuthUser> login(String email, String password)`, `Future<void> logout()`)
  - `authControllerProvider` (`AsyncNotifierProvider<AuthController, AuthUser?>`)
  - `LoginScreen`

- [ ] **Step 1: Write failing tests for `AuthController` and `LoginScreen`**

In `test/features/auth/auth_controller_test.dart`:
- `restoreSession emits AuthUser when repository returns a valid user`
- `login updates state to AuthUser on success and sets error message on AuthFailure`
- `logout clears state to null`

In `test/features/auth/login_screen_test.dart`:
- `renders BrandLogo, email/password fields, submit button, and displays error alert on failed login`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/auth/`
Expected: FAIL.

- [ ] **Step 3: Implement Auth domain, PocketBase repository, Riverpod controller, and Login screen widgets**

Split `LoginScreen` cleanly into `LoginBackdrop` (dark vignette), `LoginCard` (flat dark card with `white/15` border matching `app/login/page.tsx`), and `TvTextField` (D-pad focusable input that activates Android TV keyboard on `Select/Enter`).

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/features/auth/`
Expected: PASS.

---

### Task 5: Google TV Platform Bridge (`TvLauncherBridge` Dart + Kotlin `WatchNextManager` & Leanback Config)

**Files:**
- Create: `lib/platform/tv_launcher/watch_next_program.dart`
- Create: `lib/platform/tv_launcher/tv_launcher_bridge.dart`
- Create: `lib/platform/tv_launcher/android_tv_launcher_bridge.dart`
- Create: `lib/platform/tv_launcher/noop_tv_launcher_bridge.dart`
- Create: `lib/platform/tv_launcher/tv_launcher_providers.dart`
- Create: `android/app/src/main/kotlin/site/isaacdev/lisstv/tv/MainActivity.kt`
- Create: `android/app/src/main/kotlin/site/isaacdev/lisstv/tv/WatchNextManager.kt`
- Delete: `android/app/src/main/kotlin/com/example/lisstv_smarttv/MainActivity.kt`
- Modify: `android/app/build.gradle.kts`
- Modify: `android/app/src/main/AndroidManifest.xml`
- Create: `android/app/src/main/res/drawable/tv_banner.png` (320×180 generated from `assets/images/logo.png` centered on `#090A0C`)
- Modify: `android/app/src/main/res/mipmap-*/ic_launcher.png` (generated from `assets/images/logo.png`)
- Test: `test/platform/tv_launcher/android_tv_launcher_bridge_test.dart`

**Interfaces:**
- Consumes: `UrlResolver`, `MediaFormatters` (Task 1).
- Produces:
  - `enum WatchNextKind { continueWatching, nextEpisode }`
  - `WatchNextProgram({required String internalId, required String title, required String description, required String posterArtUri, required bool isSerie, required WatchNextKind kind, required int positionMs, required int durationMs, required Uri intentUri})` + `toMap()`
  - `abstract class TvLauncherBridge` (`upsertWatchNext`, `removeWatchNext`, `syncWatchNextList`, `getInitialDeepLink`, `deepLinkStream`)
  - `tvLauncherBridgeProvider` (selects `AndroidTvLauncherBridge` on Android, `NoOpTvLauncherBridge` elsewhere).
  - Deep link URI format: `lisstv://play?link=<normalized>&provider=<id>&startTime=<sec>&title=<t>&image=<img>&bg=<bg>`.

- [ ] **Step 1: Write failing unit tests for `WatchNextProgram` and `AndroidTvLauncherBridge`**

In `test/platform/tv_launcher/android_tv_launcher_bridge_test.dart` (using `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler`):
- `upsertWatchNext sends serialized WatchNextProgram map over MethodChannel site.isaacdev.lisstv.tv/launcher`
- `removeWatchNext sends normalized internalId`
- `getInitialDeepLink parses lisstv://play URI returned by platform channel`
- `buildPlayDeepLink encodes link, provider, and startTime cleanly`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/platform/tv_launcher/`
Expected: FAIL.

- [ ] **Step 3: Implement Dart `TvLauncherBridge` layer, Android Leanback manifest/Gradle config, Kotlin `WatchNextManager.kt` + `MainActivity.kt`, and generate TV banner & launcher icons**

- In `android/app/build.gradle.kts`: set `namespace = "site.isaacdev.lisstv.tv"`, `applicationId = "site.isaacdev.lisstv.tv"`, `minSdk = 24`, add `implementation("androidx.tvprovider:tvprovider:1.0.0")`.
- In `AndroidManifest.xml`: add `INTERNET`, `android.hardware.touchscreen` (`required="false"`), `android.software.leanback` (`required="false"`), `android:banner="@drawable/tv_banner"`, `LEANBACK_LAUNCHER` category, and `VIEW`/`DEFAULT`/`BROWSABLE` intent filter for `scheme="lisstv"` `host="play"`.
- In `WatchNextManager.kt`: implement `upsertWatchNext`, `removeWatchNext`, `syncWatchNextList` using `TvContractCompat.WatchNextPrograms` (`ContentResolver` query by `COLUMN_INTERNAL_PROVIDER_ID` to update in place or insert, avoiding duplicates).
- In `MainActivity.kt`: wire `MethodChannel("site.isaacdev.lisstv.tv/launcher")` and `EventChannel("site.isaacdev.lisstv.tv/deep_links")`, capturing both cold-start `intent.data` and `onNewIntent`.
- Generate `tv_banner.png` (`320x180` `#090A0C` canvas with `assets/images/logo.png` centered) and launcher icons from `assets/images/logo.png`.

- [ ] **Step 4: Run tests**

Run: `flutter test test/platform/tv_launcher/`
Expected: PASS.

---

### Task 6: Providers, Catalog & Continue Watching Data/Domain Layer

**Files:**
- Create: `lib/features/home/domain/entities/provider_info.dart`
- Create: `lib/features/home/domain/entities/media_item.dart`
- Create: `lib/features/home/domain/entities/catalog_page.dart`
- Create: `lib/features/home/domain/entities/continue_watching_item.dart`
- Create: `lib/features/home/domain/repositories/catalog_repository.dart`
- Create: `lib/features/home/domain/repositories/continue_watching_repository.dart`
- Create: `lib/features/home/data/catalog_api_repository.dart`
- Create: `lib/features/home/data/pocketbase_continue_watching_repository.dart`
- Create: `lib/features/home/presentation/controllers/providers_controller.dart`
- Create: `lib/features/home/presentation/controllers/catalog_controller.dart`
- Create: `lib/features/home/presentation/controllers/continue_watching_controller.dart`
- Test: `test/features/home/catalog_repository_test.dart`
- Test: `test/features/home/continue_watching_controller_test.dart`

**Interfaces:**
- Consumes: `ApiClient`, `PocketBaseClient` (Task 2), `TvLauncherBridge`, `WatchNextProgram` (Task 5), `UrlResolver`, `MediaFormatters` (Task 1).
- Produces:
  - `ProviderInfo`, `MediaItem`, `CatalogPage`, `ContinueWatchingItem`
  - `CatalogRepository` (`getProviders()`, `getCatalog({String? provider, String? filter, String? search, int page = 1})`)
  - `ContinueWatchingRepository` (`fetchAll()`, `upsert(ContinueWatchingItem item, {String? removeLink})`, `remove(String link)`)
  - `providersControllerProvider`, `catalogControllerProvider(CatalogQuery)`, `continueWatchingControllerProvider`

- [ ] **Step 1: Write failing unit tests for `CatalogApiRepository` and `ContinueWatchingController`**

In `test/features/home/catalog_repository_test.dart`:
- `maps /api/v1/providers response and /api/v1/catalog items with resolved image URLs`

In `test/features/home/continue_watching_controller_test.dart`:
- `reverses PocketBase chronological list so most recent appears first and syncs Watch Next list`
- `remove deletes item by normalized link from PocketBase and calls bridge.removeWatchNext`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/home/`
Expected: FAIL.

- [ ] **Step 3: Implement domain entities, repositories, and Riverpod controllers**

`ProvidersController` persists selected provider ID in `SharedPreferences` and falls back to `activeProvider` from API (default `"megadede"`). `PocketBaseContinueWatchingRepository` preserves exact web JSON structure and chronological ordering on write (`updated.reversed` when reading, oldest-first when writing).

- [ ] **Step 4: Run tests**

Run: `flutter test test/features/home/`
Expected: PASS.

---

### Task 7: Top Navbar & Home Screen (`Inicio`, `Películas`, `Series`, Hero, Continue Watching, Catalog Grid)

**Files:**
- Create: `lib/core/widgets/layout/tv_top_navbar.dart`
- Create: `lib/core/widgets/layout/nav_link_item.dart`
- Create: `lib/core/widgets/layout/provider_selector_button.dart`
- Create: `lib/core/widgets/layout/provider_selector_dialog.dart`
- Create: `lib/features/home/presentation/screens/home_screen.dart`
- Create: `lib/features/home/presentation/widgets/hero/home_hero.dart`
- Create: `lib/features/home/presentation/widgets/hero/hero_metadata_row.dart`
- Create: `lib/features/home/presentation/widgets/hero/hero_action_buttons.dart`
- Create: `lib/features/home/presentation/widgets/hero/home_hero_skeleton.dart`
- Create: `lib/features/home/presentation/widgets/continue_watching/continue_watching_section.dart`
- Create: `lib/features/home/presentation/widgets/continue_watching/panoramic_continue_card.dart`
- Create: `lib/features/home/presentation/widgets/continue_watching/continue_progress_bar.dart`
- Create: `lib/features/home/presentation/widgets/catalog/catalog_section_header.dart`
- Create: `lib/features/home/presentation/widgets/catalog/catalog_poster_grid.dart`
- Test: `test/features/home/tv_top_navbar_test.dart`
- Test: `test/features/home/home_screen_test.dart`

**Interfaces:**
- Consumes: Task 3 widgets, Task 6 controllers, `DetailRepository` interface (or a lightweight `HeroDetailLoader` provider wired in Task 9).
- Produces:
  - `TvTopNavbar` (reused on Home, My List, Search)
  - `HomeScreen({String? filter})`

- [ ] **Step 1: Write failing widget tests for `TvTopNavbar` and `HomeScreen`**

In `test/features/home/tv_top_navbar_test.dart`:
- `hides Películas tab when active provider has supportsMovies == false (Review Focus #3)`
- `hides Series tab when active provider has supportsSeries == false`

In `test/features/home/home_screen_test.dart`:
- `renders HomeHero, ContinueWatchingSection, and CatalogPosterGrid`
- `redirects to Inicio when active provider switches to one that does not support current filter (Review Focus #3)`
- `moves focus to TvTopNavbar when Back is pressed while focused in catalog grid`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/home/tv_top_navbar_test.dart test/features/home/home_screen_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement Top Navbar and Home Screen decomposed into small widgets**

- `TvTopNavbar` matches web (`BrandLogo`, `Inicio`, `Películas`, `Series`, `Mi Lista`, `ProviderSelectorButton`, Search icon, Profile avatar), transitioning to solid `#090A0C` when scrolled.
- `HomeScreen` coordinates vertical scroll, infinite pagination near bottom, `Back`-to-navbar focus shortcut, and long-press/Menu context dialog on `PanoramicContinueCard` ("Reanudar", "Ver detalles", "Quitar de Continuar viendo").

- [ ] **Step 4: Run tests and analyzer**

Run: `flutter test test/features/home/ && flutter analyze`
Expected: PASS.

---

### Task 8: Search & My List Features

**Files:**
- Create: `lib/features/search/presentation/controllers/search_controller.dart`
- Create: `lib/features/search/presentation/screens/search_screen.dart`
- Create: `lib/features/search/presentation/widgets/search_input_bar.dart`
- Create: `lib/features/search/presentation/widgets/search_results_grid.dart`
- Create: `lib/features/my_list/domain/entities/favorite_item.dart`
- Create: `lib/features/my_list/domain/repositories/favorites_repository.dart`
- Create: `lib/features/my_list/data/pocketbase_favorites_repository.dart`
- Create: `lib/features/my_list/presentation/controllers/favorites_controller.dart`
- Create: `lib/features/my_list/presentation/screens/my_list_screen.dart`
- Create: `lib/features/my_list/presentation/widgets/favorite_poster_card.dart`
- Test: `test/features/my_list/favorites_controller_test.dart`
- Test: `test/features/search/search_controller_test.dart`

**Interfaces:**
- Consumes: `CatalogRepository` (Task 6), `PocketBaseClient` (Task 2), `TvTopNavbar`, `PosterCard`, `TvFocusable` (Tasks 3 & 7).
- Produces:
  - `favoritesControllerProvider` (`toggleFavorite`, `isFavorite`, `removeFavorite`)
  - `SearchScreen`, `MyListScreen`

- [ ] **Step 1: Write failing tests for `FavoritesController` and `SearchController`**

In `test/features/my_list/favorites_controller_test.dart`:
- `toggleFavorite adds item at index 0, deduplicates by normalized link, and syncs to PocketBase`
- `toggleFavorite removes existing item and syncs to PocketBase`

In `test/features/search/search_controller_test.dart`:
- `debounces query and calls CatalogRepository.getCatalog with search param`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/my_list/ test/features/search/`
Expected: FAIL.

- [ ] **Step 3: Implement Search and My List features**

`MyListScreen` shows global bookmarks across providers; long-press / Menu opens context action *"Quitar de Mi Lista"*.

- [ ] **Step 4: Run tests**

Run: `flutter test test/features/my_list/ test/features/search/`
Expected: PASS.

---

### Task 9: Detail & Episodes Feature

**Files:**
- Create: `lib/features/detail/domain/entities/episode.dart`
- Create: `lib/features/detail/domain/entities/season.dart`
- Create: `lib/features/detail/domain/entities/media_detail.dart`
- Create: `lib/features/detail/domain/repositories/detail_repository.dart`
- Create: `lib/features/detail/data/detail_api_repository.dart`
- Create: `lib/features/detail/presentation/controllers/detail_controller.dart`
- Create: `lib/features/detail/presentation/screens/detail_screen.dart`
- Create: `lib/features/detail/presentation/widgets/detail_hero_backdrop.dart`
- Create: `lib/features/detail/presentation/widgets/detail_meta_chips.dart`
- Create: `lib/features/detail/presentation/widgets/detail_action_bar.dart`
- Create: `lib/features/detail/presentation/widgets/season_selector.dart`
- Create: `lib/features/detail/presentation/widgets/episode_row_tile.dart`
- Create: `lib/features/detail/presentation/widgets/detail_skeleton.dart`
- Test: `test/features/detail/detail_repository_test.dart`
- Test: `test/features/detail/detail_screen_test.dart`

**Interfaces:**
- Consumes: `ApiClient` (Task 2), `favoritesControllerProvider` (Task 8), `TvFocusable`, `AppShimmer`, `RatingBadge` (Task 3).
- Produces:
  - `MediaDetail`, `Season`, `Episode`, `DetailRepository` (`getDetail(String link, {String? provider})`)
  - `detailRepositoryProvider`, `detailControllerProvider(DetailQuery)`
  - `DetailScreen({required String link, String? provider})`
  - Helper `buildNextEpisodeChain(String seriesTitle, List<Season> seasons, Episode current, String? provider)` -> `ContinueWatchingItem?`

- [ ] **Step 1: Write failing tests for `DetailApiRepository`, next-episode chain, and `DetailScreen`**

In `test/features/detail/detail_repository_test.dart`:
- `parses V1MediaDetail with seasons/episodes and resolves relative image URLs`
- `buildNextEpisodeChain links episodes across seasons in order`

In `test/features/detail/detail_screen_test.dart`:
- `renders backdrop, metadata, Reproducir & Mi Lista buttons for movie`
- `renders SeasonSelector and EpisodeRowTile list for series and switches active season`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/detail/`
Expected: FAIL.

- [ ] **Step 3: Implement Detail domain, API repository, controller, and decomposed widgets; connect Home Hero detail enrichment to `detailRepositoryProvider`**

- [ ] **Step 4: Run tests**

Run: `flutter test test/features/detail/`
Expected: PASS.

---

### Task 10: Native Video Player & Progress Sync Feature

**Files:**
- Create: `lib/features/player/domain/entities/stream_source.dart`
- Create: `lib/features/player/domain/entities/playback_request.dart`
- Create: `lib/features/player/domain/repositories/stream_repository.dart`
- Create: `lib/features/player/data/stream_api_repository.dart`
- Create: `lib/features/player/presentation/controllers/playback_progress_sync.dart`
- Create: `lib/features/player/presentation/controllers/player_controller.dart`
- Create: `lib/features/player/presentation/screens/player_screen.dart`
- Create: `lib/features/player/presentation/widgets/player_controls_overlay.dart`
- Create: `lib/features/player/presentation/widgets/tv_progress_slider.dart`
- Create: `lib/features/player/presentation/widgets/player_control_button.dart`
- Create: `lib/features/player/presentation/widgets/next_episode_banner.dart`
- Create: `lib/features/player/presentation/widgets/player_error_overlay.dart`
- Test: `test/features/player/playback_progress_sync_test.dart`
- Test: `test/features/player/player_controller_test.dart`

**Interfaces:**
- Consumes: `ApiClient` (Task 2), `ContinueWatchingRepository` (Task 6), `DetailRepository` (Task 9), `TvLauncherBridge` (Task 5), `TvFocusable` (Task 3).
- Produces:
  - `StreamSource({String? url, String? fallbackUrl, Map<String, String> headers, String? referer})`
  - `PlaybackRequest({required String link, String? title, String? image, String? backgroundImage, String? provider, Map<String, dynamic>? context, double startTime = 0, ContinueWatchingItem? next})`
  - `PlaybackProgressSync` (pure logic class testable without ExoPlayer!)
  - `PlayerScreen({required PlaybackRequest request, bool needsHydration = false})`

- [ ] **Step 1: Write failing unit tests for `PlaybackProgressSync` and `PlayerController` hydration/fallback**

In `test/features/player/playback_progress_sync_test.dart`:
- `ignores tick when startTime > 20 and currentTime < 5 (Review Focus #4)`
- `syncs to PocketBase and Watch Next after 78s interval and on explicit flush(force: true)`
- `removes movie from continueWatching and Watch Next when remaining < 180s`
- `advances series to next episode with WATCH_NEXT_TYPE_NEXT when remaining < 180s`

In `test/features/player/player_controller_test.dart`:
- `hydrates deep link from PocketBase continueWatching first, recovering context, next, and latest currentTime (Review Focus #5)`
- `falls back to DetailRepository.getDetail when deep-linked item is not in continueWatching (Review Focus #5)`
- `switches automatically to fallbackUrl when primary stream initialization fails`

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/features/player/`
Expected: FAIL.

- [ ] **Step 3: Implement Stream repository, `PlaybackProgressSync`, `PlayerController`, and decomposed Player UI widgets**

- `PlayerScreen` enables `WakelockPlus`, wraps `VideoPlayer` (Media3 ExoPlayer) with `httpHeaders` (merging `headers` + `Referer`), maps D-pad (`Select`, `ArrowLeft`/`ArrowRight` ±10s / hold ±30s, `MediaPlayPause`, `MediaFastForward`, `MediaRewind`, `Back`), auto-hides controls after 4s while playing, shows `NextEpisodeBanner` within 180s of end, and flushes progress on pause, exit, and `AppLifecycleState.paused`.

- [ ] **Step 4: Run tests**

Run: `flutter test test/features/player/`
Expected: PASS.

---

### Task 11: Profile Feature, App Router, Deep Link Wiring & Full Verification

**Files:**
- Create: `lib/features/profile/domain/entities/avatar_item.dart`
- Create: `lib/features/profile/domain/repositories/profile_repository.dart`
- Create: `lib/features/profile/data/pocketbase_profile_repository.dart`
- Create: `lib/features/profile/presentation/controllers/profile_controller.dart`
- Create: `lib/features/profile/presentation/screens/profile_screen.dart`
- Create: `lib/features/profile/presentation/widgets/profile_header_card.dart`
- Create: `lib/features/profile/presentation/widgets/avatar_picker_grid.dart`
- Create: `lib/app/router/app_routes.dart`
- Create: `lib/app/router/app_router.dart`
- Create: `lib/app/app.dart`
- Modify: `lib/main.dart`
- Delete: `test/widget_test.dart` (default Flutter counter test)
- Test: `test/app/app_router_test.dart`

**Interfaces:**
- Consumes: All features (Tasks 4–10), `TvLauncherBridge` (Task 5), `AppTheme` (Task 1).
- Produces: Complete runnable `LissTvApp` entry point with auth guards, pending deep-link handoff after login, and global TV keyboard shortcuts.

- [ ] **Step 1: Write failing tests for `AppRouter` auth guard & pending deep-link handoff**

In `test/app/app_router_test.dart`:
- `redirects unauthenticated user to /login and preserves pending lisstv://play deep link (Review Focus #5)`
- `navigates to /player with needsHydration: true immediately after login completes when pending deep link exists`

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/app/app_router_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement Profile feature, `AppRouter`, `LissTvApp`, and `lib/main.dart`**

`PocketBaseProfileRepository` fetches `avatars` (`sort: "category,name"`) and uploads selected avatar image via multipart field `"avatar"` to `users`. `AppRouter` listens to `authControllerProvider` and `tvLauncherBridgeProvider.deepLinkStream`, preserving any cold/warm `lisstv://play` URI across login.

- [ ] **Step 4: Run full verification suite (analyzer + all tests + Android debug APK build)**

Run: `flutter analyze && flutter test && flutter build apk --debug`
Expected:
- `flutter analyze`: No issues found.
- `flutter test`: All tests pass.
- `flutter build apk --debug`: Built `build/app/outputs/flutter-apk/app-debug.apk` successfully (verifying Kotlin `WatchNextManager.kt`, `androidx.tvprovider`, `AndroidManifest.xml`, and resources compile cleanly).
