enum PlaybackRecoveryAction {
  retryDirectWithoutProxy,
  reResolveSession,
  switchToFallback,
  giveUp,
}

class PlaybackRecoveryPolicy {
  PlaybackRecoveryPolicy({
    this.stableProgressResetSeconds = 5.0,
  });

  final double stableProgressResetSeconds;

  double _lastKnownPositionSeconds = 0.0;
  double? _lastRecoveryPositionSeconds;
  bool _triedDirectWithoutProxy = false;
  bool _triedReResolve = false;
  bool _triedFallback = false;

  double get lastKnownPositionSeconds => _lastKnownPositionSeconds;

  void recordProgress(double positionSeconds) {
    if (!positionSeconds.isFinite || positionSeconds < 0) return;
    if (positionSeconds > 0 || _lastKnownPositionSeconds == 0) {
      _lastKnownPositionSeconds = positionSeconds;
    }

    final recoveryAnchor = _lastRecoveryPositionSeconds;
    if (recoveryAnchor != null &&
        (positionSeconds - recoveryAnchor).abs() >= stableProgressResetSeconds) {
      _clearAttempts();
    }
  }

  PlaybackRecoveryAction nextAction({
    required bool usingProxy,
    required bool hasDistinctFallback,
    required bool usingFallback,
  }) {
    if (usingProxy && !_triedDirectWithoutProxy) {
      _triedDirectWithoutProxy = true;
      _lastRecoveryPositionSeconds = _lastKnownPositionSeconds;
      return PlaybackRecoveryAction.retryDirectWithoutProxy;
    }

    if (!_triedReResolve) {
      _triedReResolve = true;
      _lastRecoveryPositionSeconds = _lastKnownPositionSeconds;
      return PlaybackRecoveryAction.reResolveSession;
    }

    if (hasDistinctFallback && !usingFallback && !_triedFallback) {
      _triedFallback = true;
      _lastRecoveryPositionSeconds = _lastKnownPositionSeconds;
      return PlaybackRecoveryAction.switchToFallback;
    }

    return PlaybackRecoveryAction.giveUp;
  }

  void reset({double initialPositionSeconds = 0.0}) {
    _lastKnownPositionSeconds =
        initialPositionSeconds.isFinite && initialPositionSeconds > 0
            ? initialPositionSeconds
            : 0.0;
    _clearAttempts();
  }

  void _clearAttempts() {
    _lastRecoveryPositionSeconds = null;
    _triedDirectWithoutProxy = false;
    _triedReResolve = false;
    _triedFallback = false;
  }
}
