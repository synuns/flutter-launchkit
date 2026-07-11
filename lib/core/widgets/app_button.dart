import 'package:flutter/material.dart';

final class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.semanticLabel,
    this.loadingSemanticLabel,
    this.isLoading = false,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? semanticLabel;
  final String? loadingSemanticLabel;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final resolvedSemanticLabel = isLoading
        ? loadingSemanticLabel ?? semanticLabel ?? label
        : semanticLabel ?? label;
    final button = FilledButton(
      onPressed: enabled ? onPressed : null,
      child: Semantics(
        label: resolvedSemanticLabel,
        excludeSemantics: true,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Opacity(opacity: isLoading ? 0 : 1, child: Text(label)),
            if (isLoading)
              const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
      ),
    );

    return SizedBox(width: expand ? double.infinity : null, child: button);
  }
}
