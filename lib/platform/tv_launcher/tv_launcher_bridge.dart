import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

abstract class TvLauncherBridge {
  Future<void> upsertWatchNext(WatchNextProgram program);
  Future<void> removeWatchNext(String internalId);
  Future<void> syncWatchNextList(List<WatchNextProgram> programs);
  Future<Uri?> getInitialDeepLink();
  Stream<Uri> get deepLinkStream;

  Future<String?> openNativeTextInput({
    required String title,
    required String initialValue,
    required String hint,
    bool obscureText = false,
    bool isEmail = false,
  });

  Future<String?> startVoiceSearch({
    String prompt = 'Di el nombre de una película o serie',
  });
}
