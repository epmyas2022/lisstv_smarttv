import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

class NoOpTvLauncherBridge implements TvLauncherBridge {
  const NoOpTvLauncherBridge();

  @override
  Future<void> upsertWatchNext(WatchNextProgram program) async {}

  @override
  Future<void> removeWatchNext(String internalId) async {}

  @override
  Future<void> syncWatchNextList(List<WatchNextProgram> programs) async {}

  @override
  Future<Uri?> getInitialDeepLink() async => null;

  @override
  Stream<Uri> get deepLinkStream => const Stream.empty();

  @override
  Future<String?> openNativeTextInput({
    required String title,
    required String initialValue,
    required String hint,
    bool obscureText = false,
    bool isEmail = false,
  }) async =>
      null;

  @override
  Future<String?> startVoiceSearch({
    String prompt = 'Di el nombre de una película o serie',
  }) async =>
      null;
}
