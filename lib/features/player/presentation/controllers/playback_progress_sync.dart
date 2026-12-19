import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_bridge.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

class PlaybackProgressSync {
  PlaybackProgressSync({
    required this.item,
    required this.continueRepo,
    required this.tvBridge,
    this.replacedLink,
  }) : _lastSavedTime = item.startTime;

  final ContinueWatchingItem item;
  final ContinueWatchingRepository continueRepo;
  final TvLauncherBridge tvBridge;
  final String? replacedLink;

  bool _completedHandled = false;
  bool _hasRemovedReplacedLink = false;
  double _lastSavedTime;
  double _lastRemoteSyncTime = 0;

  Future<void> onProgress({
    required double currentTime,
    required double duration,
    bool force = false,
  }) async {
    if (_completedHandled) return;
    if (item.startTime > 20 && currentTime < 5) return;

    if (duration > 0 &&
        (duration - currentTime).abs() < AppConfig.completionThresholdSeconds) {
      _completedHandled = true;
      await _handleCompletion();
      return;
    }

    if (!force &&
        (currentTime - _lastSavedTime).abs() <
            AppConfig.localSyncIntervalSeconds) {
      return;
    }

    _lastSavedTime = currentTime;
    final shouldSyncRemote = force ||
        _lastRemoteSyncTime == 0 ||
        (currentTime - _lastRemoteSyncTime).abs() >
            AppConfig.pbSyncIntervalSeconds;

    if (!shouldSyncRemote) return;
    _lastRemoteSyncTime = currentTime;

    final updated = item.copyWith(
      currentTime: currentTime,
      duration: duration,
      startTime: currentTime,
    );
    final linkToRemove =
        !_hasRemovedReplacedLink &&
                replacedLink != null &&
                replacedLink != item.normalizedLink
            ? replacedLink
            : null;
    await continueRepo.upsert(updated, removeLink: linkToRemove);
    if (linkToRemove != null) {
      _hasRemovedReplacedLink = true;
      await tvBridge.removeWatchNext(linkToRemove);
    }
    await tvBridge.upsertWatchNext(
      updated.toWatchNextProgram(kindOverride: WatchNextKind.continueWatching),
    );
  }

  Future<void> _handleCompletion() async {
    final nextEp = item.next;
    await tvBridge.removeWatchNext(item.normalizedLink);

    if (nextEp == null) {
      await continueRepo.remove(item.normalizedLink);
      return;
    }

    final resolvedNext = nextEp.copyWith(
      provider: nextEp.provider ?? item.provider,
      currentTime: 0,
      duration: 0,
      startTime: 0,
    );
    await continueRepo.upsert(resolvedNext, removeLink: item.normalizedLink);
    await tvBridge.upsertWatchNext(
      resolvedNext.toWatchNextProgram(kindOverride: WatchNextKind.nextEpisode),
    );
  }
}
