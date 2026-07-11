import 'package:flutter/material.dart';
import 'package:launchkit/app/theme/app_colors.dart';
import 'package:launchkit/app/theme/app_typography.dart';

abstract final class AppTheme {
  static ThemeData light(Color seedColor) {
    return _build(
      seedColor: seedColor,
      brightness: Brightness.light,
      canvasColor: AppColors.lightCanvas,
    );
  }

  static ThemeData dark(Color seedColor) {
    return _build(
      seedColor: seedColor,
      brightness: Brightness.dark,
      canvasColor: AppColors.darkCanvas,
    );
  }

  static ThemeData _build({
    required Color seedColor,
    required Brightness brightness,
    required Color canvasColor,
  }) {
    final generatedScheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );
    final colorScheme = generatedScheme.copyWith(
      surface: canvasColor,
      outline: AppColors.neutralOutline,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvasColor,
    );

    return base.copyWith(
      textTheme: AppTypography.apply(base.textTheme),
      appBarTheme: AppBarTheme(
        backgroundColor: canvasColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        surfaceTintColor: colorScheme.surfaceTint,
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: WidgetStatePropertyAll<Size>(Size(0, 48)),
          padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
            EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          ),
        ),
      ),
      cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        space: 1,
      ),
    );
  }
}
