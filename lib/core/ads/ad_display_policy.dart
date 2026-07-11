enum AdDisplayReason {
  eligible,
  premium,
  noCompletions,
  firstCompletion,
  intervalNotReached,
  cooldownActive,
  invalidLastShownAt,
  notReady,
  invalidConfiguration,
  invalidCompletionCount,
}

final class AdDisplayDecision {
  const AdDisplayDecision(this.reason);

  final AdDisplayReason reason;

  bool get shouldShow => reason == AdDisplayReason.eligible;
}

abstract final class AdDisplayPolicy {
  static AdDisplayDecision evaluate({
    required bool isPremium,
    required int completedCount,
    required DateTime? lastShownAt,
    required DateTime now,
    required int interval,
    required Duration cooldown,
    required bool isReady,
  }) {
    if (isPremium) {
      return const AdDisplayDecision(AdDisplayReason.premium);
    }
    if (completedCount < 0) {
      return const AdDisplayDecision(AdDisplayReason.invalidCompletionCount);
    }
    if (completedCount == 0) {
      return const AdDisplayDecision(AdDisplayReason.noCompletions);
    }
    if (completedCount == 1) {
      return const AdDisplayDecision(AdDisplayReason.firstCompletion);
    }
    if (interval <= 0 || cooldown.isNegative) {
      return const AdDisplayDecision(AdDisplayReason.invalidConfiguration);
    }
    if (completedCount % interval != 0) {
      return const AdDisplayDecision(AdDisplayReason.intervalNotReached);
    }
    if (lastShownAt != null) {
      if (lastShownAt.isAfter(now)) {
        return const AdDisplayDecision(AdDisplayReason.invalidLastShownAt);
      }
      if (now.difference(lastShownAt) < cooldown) {
        return const AdDisplayDecision(AdDisplayReason.cooldownActive);
      }
    }
    if (!isReady) {
      return const AdDisplayDecision(AdDisplayReason.notReady);
    }
    return const AdDisplayDecision(AdDisplayReason.eligible);
  }
}
