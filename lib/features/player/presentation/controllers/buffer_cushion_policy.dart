class BufferCushionPolicy {
  BufferCushionPolicy({
    this.sustainedBufferingThreshold = const Duration(milliseconds: 1500),
    this.rebufferCooldown = const Duration(seconds: 8),
  });

  static const int startupMinSegments = 3;
  static const double startupMinSeconds = 12.0;
  static const Duration startupMaxWait = Duration(seconds: 7);

  static const int rebufferMinSegments = 2;
  static const double rebufferMinSeconds = 8.0;
  static const Duration rebufferMaxWait = Duration(seconds: 6);

  final Duration sustainedBufferingThreshold;
  final Duration rebufferCooldown;

  DateTime? _bufferingStartedAt;
  DateTime? _lastRebufferCompletedAt;

  bool evaluateTick({
    required bool isPlaying,
    required bool isBuffering,
    required bool userPaused,
    required bool isCushioning,
    required int cachedAheadSegments,
    required DateTime now,
  }) {
    if (!isPlaying ||
        !isBuffering ||
        userPaused ||
        isCushioning ||
        cachedAheadSegments >= 1) {
      _bufferingStartedAt = null;
      return false;
    }

    final lastCompleted = _lastRebufferCompletedAt;
    if (lastCompleted != null &&
        now.difference(lastCompleted) < rebufferCooldown) {
      _bufferingStartedAt = null;
      return false;
    }

    final startedAt = _bufferingStartedAt;
    if (startedAt == null) {
      _bufferingStartedAt = now;
      return false;
    }

    if (now.difference(startedAt) >= sustainedBufferingThreshold) {
      _bufferingStartedAt = null;
      return true;
    }

    return false;
  }

  void markRebufferCompleted(DateTime now) {
    _bufferingStartedAt = null;
    _lastRebufferCompletedAt = now;
  }

  void reset() {
    _bufferingStartedAt = null;
    _lastRebufferCompletedAt = null;
  }
}
