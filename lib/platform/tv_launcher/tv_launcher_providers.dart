import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/android_tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/noop_tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';

final tvLauncherBridgeProvider = Provider<TvLauncherBridge>((ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return AndroidTvLauncherBridge();
  }
  return const NoOpTvLauncherBridge();
});
