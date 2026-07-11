import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/core/widgets/app_error_view.dart';
import 'package:launchkit/core/widgets/app_loading_view.dart';

final class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    required this.value,
    required this.data,
    required this.loadingLabel,
    required this.errorMessage,
    this.retryLabel,
    this.onRetry,
    super.key,
  }) : assert(
         (retryLabel == null) == (onRetry == null),
         'retryLabel and onRetry must be supplied together.',
       );

  final AsyncValue<T> value;
  final Widget Function(T value) data;
  final String loadingLabel;
  final String errorMessage;
  final String? retryLabel;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      data: data,
      error: (Object error, StackTrace stackTrace) => AppErrorView(
        message: errorMessage,
        retryLabel: retryLabel,
        onRetry: onRetry,
      ),
      loading: () => AppLoadingView(label: loadingLabel),
    );
  }
}
