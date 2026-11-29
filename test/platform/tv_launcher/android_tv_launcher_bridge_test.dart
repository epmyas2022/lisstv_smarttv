import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/android_tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AndroidTvLauncherBridge.methodChannelName);
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'getInitialDeepLink') {
            return 'lisstv://play?link=%2Fpelicula%2Fdune&provider=megadede&startTime=120';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('buildPlayDeepLink encodes link, provider, and startTime cleanly', () {
    final uri = WatchNextProgram.buildPlayDeepLink(
      link: '/pelicula/dune/player/',
      provider: 'megadede',
      startTimeSeconds: 120,
      title: 'Dune',
    );
    expect(uri.scheme, 'lisstv');
    expect(uri.host, 'play');
    expect(uri.queryParameters['link'], '/pelicula/dune');
    expect(uri.queryParameters['provider'], 'megadede');
    expect(uri.queryParameters['startTime'], '120');
  });

  test('AndroidTvLauncherBridge sends upsert, remove, and parses initial deep link', () async {
    final bridge = AndroidTvLauncherBridge();
    final program = WatchNextProgram(
      internalId: '/pelicula/dune',
      title: 'Dune',
      description: '42 min restantes',
      posterArtUri: 'https://lisstv.isaacdev.site/api/image?url=abc',
      isSerie: false,
      kind: WatchNextKind.continueWatching,
      positionMs: 120000,
      durationMs: 7200000,
      intentUri: WatchNextProgram.buildPlayDeepLink(
        link: '/pelicula/dune',
        provider: 'megadede',
        startTimeSeconds: 120,
      ),
    );

    await bridge.upsertWatchNext(program);
    await bridge.removeWatchNext('/pelicula/dune/player');
    final initial = await bridge.getInitialDeepLink();

    expect(calls[0].method, 'upsertWatchNext');
    expect((calls[0].arguments as Map)['internalId'], '/pelicula/dune');
    expect(calls[1].method, 'removeWatchNext');
    expect((calls[1].arguments as Map)['internalId'], '/pelicula/dune');
    expect(initial?.queryParameters['link'], '/pelicula/dune');
  });
}
