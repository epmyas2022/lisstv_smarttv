import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/router/app_router.dart';
import 'package:lisstv_smarttv/app/router/app_routes.dart';
import 'package:lisstv_smarttv/app/theme/app_theme.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:material_ui/material_ui.dart';

class LissTvApp extends ConsumerStatefulWidget {
  const LissTvApp({super.key});

  @override
  ConsumerState<LissTvApp> createState() => _LissTvAppState();
}

class _LissTvAppState extends ConsumerState<LissTvApp> {
  StreamSubscription<Uri>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    super.dispose();
  }

  Future<void> _initDeepLinks() async {
    final bridge = ref.read(tvLauncherBridgeProvider);
    _deepLinkSub = bridge.deepLinkStream.listen(_handleIncomingUri);
    final initial = await bridge.getInitialDeepLink();
    if (initial != null) {
      _handleIncomingUri(initial);
    }
  }

  void _handleIncomingUri(Uri uri) {
    if (uri.scheme != 'lisstv' || uri.host != 'play') return;
    final req = PlaybackRequest.fromDeepLink(uri);
    if (req.normalizedLink.isEmpty) return;

    final authAsync = ref.read(authControllerProvider);
    final isLoggedIn = !authAsync.isLoading && authAsync.valueOrNull != null;
    if (!isLoggedIn) {
      ref.read(pendingDeepLinkProvider.notifier).setPending(uri);
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(appRouterProvider);
      final args = PlayerRouteArgs(request: req, needsHydration: true);
      final currentPath = router.routerDelegate.currentConfiguration.uri.path;
      if (currentPath == AppRoutes.player) {
        router.replace(AppRoutes.player, extra: args);
      } else if (currentPath == AppRoutes.splash) {
        router.go(AppRoutes.player, extra: args);
      } else {
        router.push(AppRoutes.player, extra: args);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Liss TV',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(navigationMode: NavigationMode.directional),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
