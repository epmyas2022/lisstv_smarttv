import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

class AndroidTvLauncherBridge implements TvLauncherBridge {
  static const String methodChannelName = 'site.isaacdev.lisstv.tv/launcher';
  static const String eventChannelName = 'site.isaacdev.lisstv.tv/deep_links';

  static const MethodChannel _methodChannel = MethodChannel(methodChannelName);
  static const EventChannel _eventChannel = EventChannel(eventChannelName);

  @override
  Future<void> upsertWatchNext(WatchNextProgram program) async {
    try {
      await _methodChannel.invokeMethod<void>('upsertWatchNext', program.toMap());
    } on PlatformException {
      // Ignore launcher errors on non-TV Android devices without tvprovider support.
    } on MissingPluginException {
      // Safe no-op in non-Android environments.
    }
  }

  @override
  Future<void> removeWatchNext(String internalId) async {
    try {
      await _methodChannel.invokeMethod<void>('removeWatchNext', {
        'internalId': MediaFormatters.normalizeLink(internalId),
      });
    } on PlatformException {
      // Ignore launcher errors on non-TV devices.
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  @override
  Future<void> syncWatchNextList(List<WatchNextProgram> programs) async {
    try {
      await _methodChannel.invokeMethod<void>('syncWatchNextList', {
        'programs': programs.map((p) => p.toMap()).toList(growable: false),
      });
    } on PlatformException {
      // Ignore launcher errors on non-TV devices.
    } on MissingPluginException {
      // Safe no-op.
    }
  }

  @override
  Future<Uri?> getInitialDeepLink() async {
    try {
      final raw = await _methodChannel.invokeMethod<String>('getInitialDeepLink');
      if (raw == null || raw.trim().isEmpty) return null;
      return Uri.tryParse(raw.trim());
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Stream<Uri> get deepLinkStream => _eventChannel
      .receiveBroadcastStream()
      .where((event) => event is String && event.trim().isNotEmpty)
      .map((event) => Uri.tryParse((event as String).trim()))
      .where((uri) => uri != null)
      .cast<Uri>();

  @override
  Future<String?> openNativeTextInput({
    required String title,
    required String initialValue,
    required String hint,
    bool obscureText = false,
    bool isEmail = false,
  }) async {
    try {
      return await _methodChannel.invokeMethod<String>('openNativeTextInput', {
        'title': title,
        'initialValue': initialValue,
        'hint': hint,
        'obscureText': obscureText,
        'isEmail': isEmail,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String?> startVoiceSearch({
    String prompt = 'Di el nombre de una película o serie',
  }) async {
    try {
      return await _methodChannel.invokeMethod<String>('startVoiceSearch', {
        'prompt': prompt,
      });
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
