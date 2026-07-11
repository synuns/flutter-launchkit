enum HomeActionError { persistence }

final class HomeState {
  const HomeState({
    required this.completedCount,
    this.isBusy = false,
    this.error,
  }) : assert(completedCount >= 0);

  final int completedCount;
  final bool isBusy;
  final HomeActionError? error;

  HomeState copyWith({
    int? completedCount,
    bool? isBusy,
    HomeActionError? error,
    bool clearError = false,
  }) {
    assert(!clearError || error == null);
    return HomeState(
      completedCount: completedCount ?? this.completedCount,
      isBusy: isBusy ?? this.isBusy,
      error: clearError ? null : error ?? this.error,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is HomeState &&
        other.completedCount == completedCount &&
        other.isBusy == isBusy &&
        other.error == error;
  }

  @override
  int get hashCode => Object.hash(completedCount, isBusy, error);

  @override
  String toString() {
    return 'HomeState('
        'completedCount: $completedCount, '
        'isBusy: $isBusy, '
        'error: $error)';
  }
}
