import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum BufferProfile {
  fast,
  balanced,
  high,
}

class PlaybackPreferences {
  const PlaybackPreferences({
    this.autoPlayNextEpisode = true,
    this.seekStepSeconds = 10,
    this.bufferProfile = BufferProfile.balanced,
  });

  final bool autoPlayNextEpisode;
  final int seekStepSeconds;
  final BufferProfile bufferProfile;

  int get startupMinSegments {
    switch (bufferProfile) {
      case BufferProfile.fast:
        return 2;
      case BufferProfile.balanced:
        return 3;
      case BufferProfile.high:
        return 4;
    }
  }

  double get startupMinSeconds {
    switch (bufferProfile) {
      case BufferProfile.fast:
        return 6.0;
      case BufferProfile.balanced:
        return 12.0;
      case BufferProfile.high:
        return 16.0;
    }
  }

  Duration get startupMaxWait {
    switch (bufferProfile) {
      case BufferProfile.fast:
        return const Duration(seconds: 3);
      case BufferProfile.balanced:
        return const Duration(seconds: 7);
      case BufferProfile.high:
        return const Duration(seconds: 12);
    }
  }

  PlaybackPreferences copyWith({
    bool? autoPlayNextEpisode,
    int? seekStepSeconds,
    BufferProfile? bufferProfile,
  }) {
    return PlaybackPreferences(
      autoPlayNextEpisode: autoPlayNextEpisode ?? this.autoPlayNextEpisode,
      seekStepSeconds: seekStepSeconds ?? this.seekStepSeconds,
      bufferProfile: bufferProfile ?? this.bufferProfile,
    );
  }
}

final playbackPreferencesProvider =
    AsyncNotifierProvider<PlaybackPreferencesController, PlaybackPreferences>(
  PlaybackPreferencesController.new,
);

class PlaybackPreferencesController extends AsyncNotifier<PlaybackPreferences> {
  static const _autoPlayKey = 'lisstv_pref_autoplay_next';
  static const _seekStepKey = 'lisstv_pref_seek_step';
  static const _bufferProfileKey = 'lisstv_pref_buffer_profile';

  @override
  Future<PlaybackPreferences> build() async {
    final prefs = await SharedPreferences.getInstance();
    final autoPlay = prefs.getBool(_autoPlayKey) ?? true;
    final rawSeek = prefs.getInt(_seekStepKey) ?? 10;
    final seekStep =
        (rawSeek == 10 || rawSeek == 15 || rawSeek == 30) ? rawSeek : 10;
    final rawProfile = prefs.getString(_bufferProfileKey) ?? 'balanced';
    final profile = BufferProfile.values.firstWhere(
      (p) => p.name == rawProfile,
      orElse: () => BufferProfile.balanced,
    );
    return PlaybackPreferences(
      autoPlayNextEpisode: autoPlay,
      seekStepSeconds: seekStep,
      bufferProfile: profile,
    );
  }

  Future<void> setAutoPlayNextEpisode(bool enabled) async {
    final current = state.valueOrNull ?? const PlaybackPreferences();
    final updated = current.copyWith(autoPlayNextEpisode: enabled);
    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoPlayKey, enabled);
  }

  Future<void> setSeekStepSeconds(int seconds) async {
    if (seconds != 10 && seconds != 15 && seconds != 30) return;
    final current = state.valueOrNull ?? const PlaybackPreferences();
    final updated = current.copyWith(seekStepSeconds: seconds);
    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_seekStepKey, seconds);
  }

  Future<void> setBufferProfile(BufferProfile profile) async {
    final current = state.valueOrNull ?? const PlaybackPreferences();
    final updated = current.copyWith(bufferProfile: profile);
    state = AsyncData(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_bufferProfileKey, profile.name);
  }
}
