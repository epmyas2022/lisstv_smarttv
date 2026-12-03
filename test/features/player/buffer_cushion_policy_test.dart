import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/buffer_cushion_policy.dart';

void main() {
  group('BufferCushionPolicy', () {
    test('does not trigger before sustainedBufferingThreshold (1.5s) elapses', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0,
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 1200)),
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 1600)),
        ),
        isTrue,
      );
    });

    test('triggers even when Media3 reports isPlaying=false during STATE_BUFFERING', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0,
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 1600)),
        ),
        isTrue,
      );
    });

    test('does not trigger when cachedAheadSegments >= 1', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 1,
          now: t0,
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 1,
          now: t0.add(const Duration(seconds: 3)),
        ),
        isFalse,
      );
    });

    test('does not trigger when userPaused is true or already cushioning', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: true,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0,
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: true,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(seconds: 3)),
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: true,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(seconds: 6)),
        ),
        isFalse,
      );
    });

    test('enforces rebufferCooldown after markRebufferCompleted', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      policy.markRebufferCompleted(t0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(seconds: 2)),
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(seconds: 5)),
        ),
        isFalse,
      );

      // After 8s cooldown, start buffering at t+9s and trigger at t+10.6s.
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(seconds: 9)),
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 10600)),
        ),
        isTrue,
      );
    });

    test('resets buffering timer when isBuffering turns false', () {
      final policy = BufferCushionPolicy();
      final t0 = DateTime(2026, 12, 2, 18, 0, 0);

      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0,
        ),
        isFalse,
      );
      // Stops buffering at t+1.0s
      expect(
        policy.evaluateTick(
          isBuffering: false,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 1000)),
        ),
        isFalse,
      );
      // Starts buffering again at t+1.2s; at t+2.0s only 0.8s elapsed -> false.
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 1200)),
        ),
        isFalse,
      );
      expect(
        policy.evaluateTick(
          isBuffering: true,
          userPaused: false,
          isCushioning: false,
          cachedAheadSegments: 0,
          now: t0.add(const Duration(milliseconds: 2000)),
        ),
        isFalse,
      );
    });
  });
}
