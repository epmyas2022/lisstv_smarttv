import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lisstv_smarttv/app/router/app_routes.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/layout/brand_logo.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/auth/presentation/screens/login_screen.dart';
import 'package:lisstv_smarttv/features/detail/presentation/screens/detail_screen.dart';
import 'package:lisstv_smarttv/features/home/presentation/screens/home_screen.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/screens/live_tv_screen.dart';
import 'package:lisstv_smarttv/features/my_list/presentation/screens/my_list_screen.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/presentation/screens/player_screen.dart';
import 'package:lisstv_smarttv/features/profile/presentation/screens/profile_screen.dart';
import 'package:lisstv_smarttv/features/search/presentation/screens/search_screen.dart';
import 'package:material_ui/material_ui.dart';

class PlayerRouteArgs {
  const PlayerRouteArgs({
    required this.request,
    this.needsHydration = false,
  });

  final PlaybackRequest request;
  final bool needsHydration;
}

class PendingDeepLinkNotifier extends Notifier<Uri?> {
  @override
  Uri? build() => null;

  void setPending(Uri uri) => state = uri;

  Uri? consume() {
    final current = state;
    state = null;
    return current;
  }
}

final pendingDeepLinkProvider = NotifierProvider<PendingDeepLinkNotifier, Uri?>(
  PendingDeepLinkNotifier.new,
);

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

CustomTransitionPage<void> _cinemaPage(
  GoRouterState state,
  Widget child, {
  bool subtleScale = false,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (!subtleScale) {
        return FadeTransition(opacity: curved, child: child);
      }
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.985, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen(authControllerProvider, (_, _) => refreshNotifier.trigger());
  ref.listen(pendingDeepLinkProvider, (_, _) => refreshNotifier.trigger());

  final router = GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authAsync = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (authAsync.isLoading) {
        return loc == AppRoutes.splash ? null : AppRoutes.splash;
      }

      final isLoggedIn = authAsync.valueOrNull != null;
      if (!isLoggedIn) {
        return loc == AppRoutes.login ? null : AppRoutes.login;
      }

      final pending = ref.read(pendingDeepLinkProvider);
      if (pending != null &&
          loc != AppRoutes.player &&
          pending.scheme == 'lisstv' &&
          pending.host == 'play') {
        final req = PlaybackRequest.fromDeepLink(pending);
        Future.microtask(
          () => ref.read(pendingDeepLinkProvider.notifier).consume(),
        );
        if (req.normalizedLink.isNotEmpty) {
          return Uri(
            path: AppRoutes.player,
            queryParameters: pending.queryParameters,
          ).toString();
        }
      }

      if (loc == AppRoutes.login || loc == AppRoutes.splash) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (_, _) => const _SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (_, _) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.home,
        pageBuilder: (context, state) {
          final filter = state.uri.queryParameters['filter'];
          return _cinemaPage(
            state,
            HomeScreen(
              filter: filter,
              onNavigateFilter: (nextFilter) {
                if (nextFilter == null || nextFilter.isEmpty) {
                  context.go(AppRoutes.home);
                } else {
                  context.go('${AppRoutes.home}?filter=$nextFilter');
                }
              },
              onOpenMyList: () => context.go(AppRoutes.myList),
              onOpenLiveTv: () => context.go(AppRoutes.liveTv),
              onOpenSearch: () => context.go(AppRoutes.search),
              onOpenProfile: () => context.push(AppRoutes.profile),
              onOpenDetail: (link, provider) => context.push(
                Uri(
                  path: AppRoutes.detail,
                  queryParameters: {
                    'link': link,
                    if (provider != null && provider.isNotEmpty)
                      'provider': provider,
                  },
                ).toString(),
              ),
              onPlayItem: (item) => context.push(
                AppRoutes.player,
                extra: PlayerRouteArgs(
                  request: PlaybackRequest.fromContinueWatching(item),
                ),
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.liveTv,
        pageBuilder: (context, state) => _cinemaPage(
          state,
          LiveTvScreen(
            onNavigateFilter: (f) => context.go(
              f == null ? AppRoutes.home : '${AppRoutes.home}?filter=$f',
            ),
            onOpenMyList: () => context.go(AppRoutes.myList),
            onOpenSearch: () => context.go(AppRoutes.search),
            onOpenProfile: () async {
              await context.push(AppRoutes.profile);
            },
            onBack: () => context.go(AppRoutes.home),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.myList,
        pageBuilder: (context, state) => _cinemaPage(
          state,
          MyListScreen(
            onNavigateFilter: (f) => context.go(
              f == null ? AppRoutes.home : '${AppRoutes.home}?filter=$f',
            ),
            onOpenLiveTv: () => context.go(AppRoutes.liveTv),
            onOpenSearch: () => context.go(AppRoutes.search),
            onOpenProfile: () => context.push(AppRoutes.profile),
            onOpenDetail: (link, provider) => context.push(
              Uri(
                path: AppRoutes.detail,
                queryParameters: {
                  'link': link,
                  if (provider != null && provider.isNotEmpty)
                    'provider': provider,
                },
              ).toString(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.search,
        pageBuilder: (context, state) => _cinemaPage(
          state,
          SearchScreen(
            onNavigateFilter: (f) => context.go(
              f == null ? AppRoutes.home : '${AppRoutes.home}?filter=$f',
            ),
            onOpenMyList: () => context.go(AppRoutes.myList),
            onOpenLiveTv: () => context.go(AppRoutes.liveTv),
            onOpenProfile: () => context.push(AppRoutes.profile),
            onOpenDetail: (link, provider) => context.push(
              Uri(
                path: AppRoutes.detail,
                queryParameters: {
                  'link': link,
                  if (provider != null && provider.isNotEmpty)
                    'provider': provider,
                },
              ).toString(),
            ),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.profile,
        pageBuilder: (context, state) => _cinemaPage(
          state,
          ProfileScreen(
            onBack: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
          subtleScale: true,
        ),
      ),
      GoRoute(
        path: AppRoutes.detail,
        pageBuilder: (context, state) {
          final link = state.uri.queryParameters['link'] ?? '';
          final provider = state.uri.queryParameters['provider'];
          return _cinemaPage(
            state,
            DetailScreen(
              link: link,
              provider: provider,
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
              onPlay: (item) => context.push(
                AppRoutes.player,
                extra: PlayerRouteArgs(
                  request: PlaybackRequest.fromContinueWatching(item),
                ),
              ),
            ),
            subtleScale: true,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.player,
        pageBuilder: (context, state) {
          final extra = state.extra;
          final args = extra is PlayerRouteArgs
              ? extra
              : PlayerRouteArgs(
                  request: PlaybackRequest.fromDeepLink(state.uri),
                  needsHydration: true,
                );
          return _cinemaPage(
            state,
            PlayerScreen(
              key: ValueKey(args.request.normalizedLink),
              request: args.request,
              needsHydration: args.needsHydration,
              onBack: () =>
                  context.canPop() ? context.pop() : context.go(AppRoutes.home),
            ),
          );
        },
      ),
    ],
  );

  ref.onDispose(() {
    refreshNotifier.dispose();
    router.dispose();
  });

  return router;
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BrandLogo(height: 68),
            SizedBox(height: 24),
            CircularProgressIndicator(color: AppColors.brand),
          ],
        ),
      ),
    );
  }
}
