import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/router/app_redirect.dart';
import 'package:launchkit/app/router/route_paths.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/core/platform/external_link_providers.dart';
import 'package:launchkit/core/widgets/app_error_view.dart';
import 'package:launchkit/features/debug_menu/debug_menu_page.dart';
import 'package:launchkit/features/home/home_page.dart';
import 'package:launchkit/features/legal/legal_page.dart';
import 'package:launchkit/features/onboarding/onboarding_controller.dart';
import 'package:launchkit/features/onboarding/onboarding_page.dart';
import 'package:launchkit/features/premium/premium_page.dart';
import 'package:launchkit/features/settings/settings_page.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final config = ref.read(appConfigProvider);
  final refresh = _RouterRefreshNotifier();
  ref.listen<bool>(onboardingControllerProvider, (bool? previous, bool next) {
    if (previous != next) {
      refresh.notify();
    }
  });

  final router = GoRouter(
    initialLocation: AppRoutePaths.home,
    overridePlatformDefaultLocation: true,
    refreshListenable: refresh,
    redirect: (BuildContext context, GoRouterState state) {
      return appRedirect(
        location: state.uri,
        onboardingCompleted: ref.read(onboardingControllerProvider),
      );
    },
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutePaths.home,
        builder: (BuildContext context, GoRouterState state) {
          return HomePage(
            onOpenSettings: (BuildContext context) {
              return context.push<void>(AppRoutePaths.settings);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutePaths.onboarding,
        builder: (BuildContext context, GoRouterState state) {
          return OnboardingPage(
            onCompleted: (BuildContext context) {
              context.go(AppRoutePaths.home);
            },
          );
        },
      ),
      GoRoute(
        path: AppRoutePaths.settings,
        builder: (BuildContext context, GoRouterState state) {
          return SettingsPage(
            onOpenPremium: () =>
                unawaited(context.push<void>(AppRoutePaths.premium)),
            onOpenPrivacy: () =>
                unawaited(context.push<void>(AppRoutePaths.privacy)),
            onOpenTerms: () =>
                unawaited(context.push<void>(AppRoutePaths.terms)),
            onOpenLicenses: () =>
                unawaited(context.push<void>(AppRoutePaths.licenses)),
            onOpenDebug: config.isDevelopment
                ? () => unawaited(context.push<void>(AppRoutePaths.debug))
                : null,
          );
        },
      ),
      GoRoute(
        path: AppRoutePaths.premium,
        builder: (BuildContext context, GoRouterState state) {
          return const PremiumPage();
        },
      ),
      GoRoute(
        path: AppRoutePaths.privacy,
        builder: (BuildContext context, GoRouterState state) {
          return LegalPage(
            document: LegalDocument.privacyPolicy,
            target: config.privacyPolicyUrl,
            onOpen: ref.read(externalLinkServiceProvider).open,
          );
        },
      ),
      GoRoute(
        path: AppRoutePaths.terms,
        builder: (BuildContext context, GoRouterState state) {
          return LegalPage(
            document: LegalDocument.termsOfService,
            target: config.termsOfServiceUrl,
            onOpen: ref.read(externalLinkServiceProvider).open,
          );
        },
      ),
      GoRoute(
        path: AppRoutePaths.licenses,
        builder: (BuildContext context, GoRouterState state) {
          return _LicensesRoutePage(
            fallbackAppInfo: AppInfo(
              appName: config.displayName,
              packageName: config.applicationId,
              version: 'unknown',
              buildNumber: 'unknown',
            ),
          );
        },
      ),
      if (config.isDevelopment)
        GoRoute(
          path: AppRoutePaths.debug,
          builder: (BuildContext context, GoRouterState state) {
            return const DebugMenuPage();
          },
        ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) {
      return const _UnknownRoutePage();
    },
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

final class _RouterRefreshNotifier extends ChangeNotifier {
  void notify() {
    notifyListeners();
  }
}

final class _LicensesRoutePage extends ConsumerWidget {
  const _LicensesRoutePage({required this.fallbackAppInfo});

  final AppInfo fallbackAppInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appInfo = ref.watch(appInfoProvider).value ?? fallbackAppInfo;
    return AppLicensesPage(appInfo: appInfo);
  }
}

final class _UnknownRoutePage extends StatelessWidget {
  const _UnknownRoutePage();

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(localizations.pageNotFoundTitle)),
      body: SafeArea(
        child: AppErrorView(
          title: localizations.pageNotFoundTitle,
          message: localizations.pageNotFoundBody,
          retryLabel: localizations.pageNotFoundGoHome,
          onRetry: () => context.go(AppRoutePaths.home),
        ),
      ),
    );
  }
}
