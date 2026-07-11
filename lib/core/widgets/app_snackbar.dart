import 'package:flutter/material.dart';

abstract final class AppSnackbar {
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason> show(
    BuildContext context, {
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    bool isError = false,
  }) {
    assert(
      (actionLabel == null) == (onAction == null),
      'actionLabel and onAction must be supplied together.',
    );
    final colorScheme = Theme.of(context).colorScheme;
    final errorForegroundColor = isError ? colorScheme.onErrorContainer : null;
    return ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: errorForegroundColor == null
              ? null
              : TextStyle(color: errorForegroundColor),
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isError ? colorScheme.errorContainer : null,
        action: onAction == null
            ? null
            : SnackBarAction(
                label: actionLabel!,
                textColor: errorForegroundColor,
                disabledTextColor: errorForegroundColor,
                onPressed: onAction,
              ),
      ),
    );
  }
}
