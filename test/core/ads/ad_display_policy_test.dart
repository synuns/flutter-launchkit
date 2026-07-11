import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/ads/ad_display_policy.dart';

void main() {
  final now = DateTime.utc(2026, 7, 10, 12);

  AdDisplayDecision evaluate({
    bool isPremium = false,
    int completedCount = 3,
    DateTime? lastShownAt,
    int interval = 3,
    Duration cooldown = const Duration(minutes: 5),
    bool isReady = true,
  }) {
    return AdDisplayPolicy.evaluate(
      isPremium: isPremium,
      completedCount: completedCount,
      lastShownAt: lastShownAt,
      now: now,
      interval: interval,
      cooldown: cooldown,
      isReady: isReady,
    );
  }

  group('AdDisplayPolicy.evaluate', () {
    test('suppresses ads for premium users with a typed reason', () {
      final decision = evaluate(isPremium: true);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.premium);
    });

    test('suppresses the first completion', () {
      final decision = evaluate(completedCount: 1);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.firstCompletion);
    });

    test('suppresses state before any completion', () {
      final decision = evaluate(completedCount: 0);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.noCompletions);
    });

    test('suppresses counts that are not an interval multiple', () {
      final decision = evaluate(completedCount: 5);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.intervalNotReached);
    });

    test('allows every-N completion when other gates pass', () {
      final decision = evaluate(completedCount: 6);

      expect(decision.shouldShow, isTrue);
      expect(decision.reason, AdDisplayReason.eligible);
    });

    test('suppresses while the cooldown is active', () {
      final decision = evaluate(
        completedCount: 6,
        lastShownAt: now.subtract(const Duration(minutes: 4, seconds: 59)),
      );

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.cooldownActive);
    });

    test('allows at the exact cooldown boundary', () {
      final decision = evaluate(
        completedCount: 6,
        lastShownAt: now.subtract(const Duration(minutes: 5)),
      );

      expect(decision.shouldShow, isTrue);
      expect(decision.reason, AdDisplayReason.eligible);
    });

    test('safely denies a future or corrupt last-shown timestamp', () {
      final decision = evaluate(
        completedCount: 6,
        lastShownAt: now.add(const Duration(seconds: 1)),
      );

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.invalidLastShownAt);
    });

    test('returns a typed not-ready denial after policy gates pass', () {
      final decision = evaluate(completedCount: 6, isReady: false);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.notReady);
    });

    test('invalid configuration denies without throwing user flow', () {
      expect(() => evaluate(interval: 0), returnsNormally);
      expect(
        evaluate(interval: 0).reason,
        AdDisplayReason.invalidConfiguration,
      );
      expect(
        evaluate(cooldown: const Duration(seconds: -1)).reason,
        AdDisplayReason.invalidConfiguration,
      );
    });

    test('invalid completion state denies without throwing user flow', () {
      final decision = evaluate(completedCount: -1);

      expect(decision.shouldShow, isFalse);
      expect(decision.reason, AdDisplayReason.invalidCompletionCount);
    });
  });
}
