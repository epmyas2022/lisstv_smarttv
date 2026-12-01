import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_recovery_policy.dart';

void main() {
  test('walks recovery ladder in order: direct -> reResolve -> fallback -> giveUp', () {
    final policy = PlaybackRecoveryPolicy();
    policy.recordProgress(120.5);
    expect(policy.lastKnownPositionSeconds, 120.5);

    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: true,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.retryDirectWithoutProxy,
    );

    expect(
      policy.nextAction(
        usingProxy: false,
        hasDistinctFallback: true,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.reResolveSession,
    );

    expect(
      policy.nextAction(
        usingProxy: false,
        hasDistinctFallback: true,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.switchToFallback,
    );

    expect(
      policy.nextAction(
        usingProxy: false,
        hasDistinctFallback: true,
        usingFallback: true,
      ),
      PlaybackRecoveryAction.giveUp,
    );
  });

  test('skips fallback when none exists and gives up without looping', () {
    final policy = PlaybackRecoveryPolicy();
    policy.recordProgress(42.0);

    expect(
      policy.nextAction(
        usingProxy: false,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.reResolveSession,
    );

    expect(
      policy.nextAction(
        usingProxy: false,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.giveUp,
    );
  });

  test('resets recovery budget after playback stably progresses 5+ seconds', () {
    final policy = PlaybackRecoveryPolicy();
    policy.recordProgress(100.0);

    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.retryDirectWithoutProxy,
    );

    // Small progress (< 5s) does NOT reset budget
    policy.recordProgress(103.0);
    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.reResolveSession,
    );

    // Stable progress >= 5s resets budget so later hiccups can recover again
    policy.recordProgress(109.0);
    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.retryDirectWithoutProxy,
    );
  });

  test('ignores zero/negative progress overwrites after a valid timestamp was recorded', () {
    final policy = PlaybackRecoveryPolicy();
    policy.recordProgress(245.0);
    policy.recordProgress(0.0);
    expect(policy.lastKnownPositionSeconds, 245.0);

    policy.reset(initialPositionSeconds: 10.0);
    expect(policy.lastKnownPositionSeconds, 10.0);
  });

  test('does not reset recovery attempts on 0.0 or backward pre-seek ticks after nextAction', () {
    final policy = PlaybackRecoveryPolicy();
    policy.recordProgress(120.0);

    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.retryDirectWithoutProxy,
    );

    // Pre-seek 0.0 or early backward ticks must NOT clear recovery budget
    policy.recordProgress(0.0);
    policy.recordProgress(0.5);
    expect(policy.lastKnownPositionSeconds, 120.0);

    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.reResolveSession,
    );

    // Updating target seek position must not clear recovery budget either
    policy.setResumePosition(150.0);
    expect(policy.lastKnownPositionSeconds, 150.0);
    expect(
      policy.nextAction(
        usingProxy: true,
        hasDistinctFallback: false,
        usingFallback: false,
      ),
      PlaybackRecoveryAction.giveUp,
    );
  });
}
