import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/app_colors.dart';
import 'package:launchkit/app/theme/app_theme.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final class LaunchKitApp extends ConsumerWidget {
  const LaunchKitApp({
    required this.routerConfig,
    this.seedColor = AppColors.brand,
    super.key,
  });

  final RouterConfig<Object> routerConfig;
  final Color seedColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localizationEnabled = ref.watch(
      appConfigProvider.select((config) => config.localizationEnabled),
    );
    final locale = localizationEnabled
        ? ref.watch(localeControllerProvider)
        : const Locale('en');
    return MaterialApp.router(
      routerConfig: routerConfig,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(seedColor),
      darkTheme: AppTheme.dark(seedColor),
      themeMode: ref.watch(themeControllerProvider),
      locale: locale,
      supportedLocales: localizationEnabled
          ? AppLocalizations.supportedLocales
          : const <Locale>[Locale('en')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      onGenerateTitle: (BuildContext context) =>
          AppLocalizations.of(context).appTitle,
    );
  }
}
