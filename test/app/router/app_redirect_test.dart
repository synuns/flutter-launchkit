import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/router/app_redirect.dart';
import 'package:launchkit/app/router/route_paths.dart';

void main() {
  const requiredPaths = <String>{
    AppRoutePaths.home,
    AppRoutePaths.onboarding,
    AppRoutePaths.settings,
    AppRoutePaths.premium,
    AppRoutePaths.privacy,
    AppRoutePaths.terms,
    AppRoutePaths.licenses,
    AppRoutePaths.debug,
  };

  test('declares every required absolute route path', () {
    expect(requiredPaths, <String>{
      '/',
      '/onboarding',
      '/settings',
      '/premium',
      '/privacy',
      '/terms',
      '/licenses',
      '/debug',
    });
  });

  test('redirects every incomplete-user location except onboarding', () {
    for (final location in <String>{...requiredPaths, '/missing'}) {
      expect(
        appRedirect(location: Uri.parse(location), onboardingCompleted: false),
        location == AppRoutePaths.onboarding
            ? isNull
            : AppRoutePaths.onboarding,
        reason: location,
      );
    }
  });

  test('redirects completed users away from onboarding only', () {
    for (final location in <String>{...requiredPaths, '/missing'}) {
      expect(
        appRedirect(location: Uri.parse(location), onboardingCompleted: true),
        location == AppRoutePaths.onboarding ? AppRoutePaths.home : isNull,
        reason: location,
      );
    }
  });

  test('redirect reaches a fixed point after at most one transition', () {
    for (final completed in <bool>[false, true]) {
      for (final start in <String>{...requiredPaths, '/missing'}) {
        final first = appRedirect(
          location: Uri.parse(start),
          onboardingCompleted: completed,
        );
        final fixedLocation = Uri.parse(first ?? start);
        final second = appRedirect(
          location: fixedLocation,
          onboardingCompleted: completed,
        );

        expect(second, isNull, reason: '$completed: $start -> $first');
      }
    }
  });
}
