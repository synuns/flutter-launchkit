import 'package:launchkit/app/router/route_paths.dart';

String? appRedirect({
  required Uri location,
  required bool onboardingCompleted,
}) {
  final isOnboarding = location.path == AppRoutePaths.onboarding;
  if (!onboardingCompleted) {
    return isOnboarding ? null : AppRoutePaths.onboarding;
  }
  return isOnboarding ? AppRoutePaths.home : null;
}
