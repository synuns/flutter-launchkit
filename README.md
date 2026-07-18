# Flutter LaunchKit

Production-minded Flutter starter for small Android/iOS utility apps. It provides reusable startup, persistence, navigation, localization, observability, ads, billing, onboarding, settings, legal, debug, and test seams. Default checkout runs without Firebase credentials, live ads, or store products.

## Why these choices

- Flutter + Material 3: one mobile UI codebase with native Android/iOS packaging.
- Riverpod: explicit dependency injection and test overrides without global service locators.
- `go_router`: centralized routes and testable onboarding redirects.
- Typed SharedPreferences adapter: enough for small preferences and counters; no premature database.
- Firebase, Google Mobile Ads, billing, storage, and external links behind interfaces: UI and controllers remain testable with fake/no-op implementations.
- Two flavors and immutable `AppConfig`: development safety defaults cannot leak into production configuration.

No backend, authentication, general network layer, push notifications, Remote Config, or database is included.

## Requirements

- Flutter 3.44.4
- Dart 3.12.2 (`>=3.12.2 <4.0.0` in `pubspec.yaml`)
- Android SDK with API 24+ and Java 17
- Xcode with iOS 15+ SDK and CocoaPods for iOS builds

Check local tooling:

```bash
dart run dev/launchkit.dart doctor
```

The checked-in `.fvmrc` is the source of truth for Flutter. Use FVM or an
equivalent version manager so local and CI toolchains match it.

## First run, no Firebase

Optional integrations are config-driven. Stock template needs no Firebase files, AdMob account, store product, or signing secret.

<!-- generated-app-options -->

```bash
flutter pub get
flutter gen-l10n
flutter run --flavor development -t lib/main_development.dart
```

Production-flavor local run:

```bash
flutter run --flavor production -t lib/main_production.dart
```

Entrypoints:

| Environment | Dart entrypoint | Android/iOS ID | Defaults |
| --- | --- | --- | --- |
| development | `lib/main_development.dart` | `com.example.launchkit.dev` | debug logging; integration flags configured in entrypoint; official test ads forced when ads enabled; debug route available |
| production | `lib/main_production.dart` | `com.example.launchkit` | integrations off; no debug route; Google test ad unit IDs rejected |

`AppConfig` in `lib/app/config/app_config.dart` is the configuration boundary. It controls display/application identity, Firebase options, analytics, crash reporting, ads, billing, localization, URLs, support contact, store URLs, product/ad IDs, logging, and interstitial interval/cooldown. Bootstrap degrades an unavailable optional SDK to a no-op implementation and records diagnostics instead of blocking app startup.

## Change app identity

For manual changes, keep every retained-platform location aligned; skip native paths absent from a single-platform project:

- Dart package name and imports: `pubspec.yaml` and all `package:launchkit/...` imports.
- Android: `namespace` and `defaultConfig.applicationId` in `android/app/build.gradle.kts`; development adds `.dev`.
- Android display names: `appName` flavor placeholders in the same Gradle file.
- iOS: `PRODUCT_BUNDLE_IDENTIFIER` and `APP_DISPLAY_NAME` in all six `ios/Flutter/*-development.xcconfig` and `*-production.xcconfig` files.
- Dart runtime identities: both `AppConfig` entrypoints.
- Localized app title and identity-dependent onboarding/reset copy: `lib/l10n/app_en.arb` and `lib/l10n/app_ko.arb`.

Run `flutter gen-l10n`, format, fatal analysis, and tests after any identity change.

## Firebase Analytics and Crashlytics

Stock checkout and CI do not import an ignored `firebase_options.dart`, so clean clones compile without vendor files. Register production and `.dev` Android/iOS app identifiers, then use FlutterFire CLI to prepare vendor configuration:

```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure
```

Keep actual `firebase_options.dart`, `google-services.json`, and `GoogleService-Info.plist` files local or inject them from protected CI storage; `.gitignore` covers all three. Commit only non-credential project changes made by FlutterFire CLI. Re-run `flutterfire configure` after adding a Firebase product or platform.

Android declares Google Services `4.5.0` and Crashlytics `3.0.7`, but applies them only when either `android/app/google-services.json` exists or both flavor files exist at `android/app/src/development/google-services.json` and `android/app/src/production/google-services.json`. A lone flavor file fails early. With no config files, both plugins remain unapplied and credential-free builds keep working.

Production accepts compile-time `FirebaseOptions`, so no generated Dart import is required. Run each platform build with that platform's Firebase app values:

```bash
flutter run --flavor production -t lib/main_production.dart \
  --dart-define=LAUNCHKIT_FIREBASE_ENABLED=true \
  --dart-define=LAUNCHKIT_FIREBASE_API_KEY=platform-api-key \
  --dart-define=LAUNCHKIT_FIREBASE_APP_ID=platform-app-id \
  --dart-define=LAUNCHKIT_FIREBASE_MESSAGING_SENDER_ID=sender-id \
  --dart-define=LAUNCHKIT_FIREBASE_PROJECT_ID=project-id \
  --dart-define=LAUNCHKIT_FIREBASE_STORAGE_BUCKET=bucket-name \
  --dart-define=LAUNCHKIT_ANALYTICS_ENABLED=true \
  --dart-define=LAUNCHKIT_CRASH_REPORTING_ENABLED=true
```

Required values are API key, app ID, messaging sender ID, and project ID. Storage bucket, measurement ID (`LAUNCHKIT_FIREBASE_MEASUREMENT_ID`), and iOS bundle ID (`LAUNCHKIT_FIREBASE_IOS_BUNDLE_ID`) are optional, but optional-only or partial required configuration is rejected. Use different define sets for Android and iOS when their Firebase app values differ.

For development, enable `firebaseEnabled`, `analyticsEnabled`, and `crashReportingEnabled` in `main_development.dart` after installing matching local native config, or inject a locally generated `FirebaseOptions` there. Initializer `--firebase true` enables these seams automatically. Missing or invalid configuration degrades Analytics and Crashlytics to no-op services instead of terminating startup.

Analytics adapter: `FirebaseAnalyticsService`. Crash adapter: `FirebaseCrashReporter`. Global Flutter, platform, and zoned errors flow through active crash reporter.

### Add an analytics event

1. Add snake_case event constant to `lib/core/analytics/analytics_events.dart` and its `values` set.
2. Add parameter names to `AnalyticsParameters` if needed.
3. Inject/read `analyticsServiceProvider` in controller or application logic; do not call Firebase from widgets.
4. Add a fake-service assertion in controller/service tests.

Never send email addresses, user-entered text, stable personal identifiers, secrets, or other sensitive data in event names or parameters.

## AdMob

Development uses official Google sample app IDs in native flavor configuration and forces official banner/interstitial/rewarded test unit IDs in `AppConfig`; supplied live unit IDs are ignored. Production rejects every known official test unit ID.

Before enabling production ads, complete AdMob console app registration, consent/privacy work, store data disclosures, and device testing. Then configure each retained platform:

<!-- platform-android:start -->
Android: replace production placeholder app ID `ca-app-pub-0000000000000000~0000000000` in `android/app/build.gradle.kts`, then inject Android unit IDs:

```bash
flutter run --flavor production -t lib/main_production.dart \
  --dart-define=LAUNCHKIT_ADS_ENABLED=true \
  --dart-define=LAUNCHKIT_ANDROID_BANNER_AD_UNIT_ID=ca-app-pub-.../... \
  --dart-define=LAUNCHKIT_ANDROID_INTERSTITIAL_AD_UNIT_ID=ca-app-pub-.../... \
  --dart-define=LAUNCHKIT_ANDROID_REWARDED_AD_UNIT_ID=ca-app-pub-.../...
```
<!-- platform-android:end -->

<!-- platform-ios:start -->
iOS: replace production placeholder app ID in all three `ios/Flutter/*-production.xcconfig` files, then inject iOS unit IDs:

```bash
flutter run --flavor production -t lib/main_production.dart \
  --dart-define=LAUNCHKIT_ADS_ENABLED=true \
  --dart-define=LAUNCHKIT_IOS_BANNER_AD_UNIT_ID=ca-app-pub-.../... \
  --dart-define=LAUNCHKIT_IOS_INTERSTITIAL_AD_UNIT_ID=ca-app-pub-.../... \
  --dart-define=LAUNCHKIT_IOS_REWARDED_AD_UNIT_ID=ca-app-pub-.../...
```
<!-- platform-ios:end -->

iOS `Info.plist` includes Google's current SKAdNetwork buyer list. Re-compare it with [Google's maintained list](https://developers.google.com/admob/ios/privacy/strategies) before each store release. `AppConfig.production` accepts one complete Android triplet, one complete iOS triplet, or both; partial triplets and official test IDs are rejected.

`main_production.dart` also accepts Firebase, Analytics, Crashlytics, billing, and premium product defines documented above. Keep production values in local/CI configuration, not committed source. Dart defines are compiled into mobile binary and are configuration, not secrets.

`AdService` owns SDK operations. Pure `AdDisplayPolicy` owns eligibility. Default interstitial rule rejects premium users, first completion, non-interval completions, active cooldown, invalid timestamps/config, and unloaded ads. Change `interstitialInterval`/`interstitialCooldown` in entrypoints or edit policy with its table-driven tests. Do not put frequency rules into `GoogleMobileAdsService`.

## Billing and premium entitlement

1. Create same non-consumable premium product ID in Google Play Console and App Store Connect.
2. Complete agreements, tax/banking, tester accounts, and product availability.
3. For production, inject `LAUNCHKIT_BILLING_ENABLED=true` and `LAUNCHKIT_PREMIUM_PRODUCT_ID`; development entrypoint uses configured local product ID.
4. Test purchase, pending, cancel, failure, success, restore, and already-owned flows with store sandboxes.

```bash
flutter run --flavor production -t lib/main_production.dart \
  --dart-define=LAUNCHKIT_BILLING_ENABLED=true \
  --dart-define=LAUNCHKIT_PREMIUM_PRODUCT_ID=premium_lifetime
```

`BillingService` exposes product/entitlement snapshots; `StoreBillingService`, `FakeBillingService`, and `NoOpBillingService` implement it. UI and ad code consume `effectivePremiumProvider`, never the store SDK directly. Premium removes banner/interstitial eligibility. Development debug menu can force premium on/off; production always uses actual entitlement.

Local cached entitlement is a UX fallback, not secure proof. Before premium unlocks durable, valuable, transferable, or account-bound benefits, send store verification data to a backend, validate with Apple/Google, persist server entitlement, and make client state a cache. This starter intentionally does not implement server receipt validation.

## Localization

English and Korean ARB sources live in `lib/l10n/app_en.arb` and `app_ko.arb`.

1. Add same key and compatible placeholders to both files.
2. Run `flutter gen-l10n`.
3. Use `AppLocalizations.of(context)` in widgets.
4. Add/update locale widget tests.

Theme and locale choices persist through typed storage. `--localization false` keeps English compile-time strings needed by UI, forces English at runtime, and hides language controls.

## Folder structure

```text
lib/
  app/                 bootstrap, immutable config, providers, router, theme, locale
  core/
    ads/               SDK interface/adapters and pure display policy
    analytics/         event catalog and Firebase/fake/no-op adapters
    billing/           entitlement models, interface, store/fake/no-op adapters
    crash_reporting/   crash interface and Firebase/fake/no-op adapters
    logging/           environment-aware logger
    platform/          package metadata and external-link boundary
    storage/           typed keys and SharedPreferences/memory/fake adapters
    widgets/           small shared loading/error/empty/dialog/button primitives
  features/
    onboarding/        persisted first-run flow
    home/              removable example feature
    settings/          theme, language, premium, legal, support, licenses, debug links
    premium/           purchase/restore UI and entitlement controller
    legal/             privacy/terms/license UI
    debug_menu/        development-only diagnostics and overrides
  l10n/                English/Korean ARB and generated localizations
test/                  mirrors app/core/features plus native-config checks
android/, ios/         selected flavor-specific native packaging
```

<!-- template-only:start -->
Template repository only:

```text
test/tool/             template-maintainer initializer regressions
tool/                  cross-platform transactional project initializer
```
<!-- template-only:end -->

Detailed dependency direction: [ARCHITECTURE.md](ARCHITECTURE.md). Contribution gates: [CONTRIBUTING.md](CONTRIBUTING.md).

## Add a feature

Keep a small feature flat: `feature_page.dart`, `feature_controller.dart`, and optional immutable `feature_state.dart`, with matching tests. A simple synchronous toggle can use Riverpod `Notifier`; loading/error/data or command concurrency usually needs `AsyncNotifier` or explicit async state.

Split a complex feature only when it has independently testable layers or multiple flows: presentation widgets, application/controller logic, domain models, and data adapter. Keep platform/package imports in `core` adapters. Features may depend on `app` providers and `core` interfaces; `core` must not depend on features. Widgets render state and forward intent; controllers coordinate persistence, analytics, crash reporting, ads, or billing.

## Example feature and removal

`features/home` demonstrates synchronous immutable state plus an async command: persisted action count, analytics, failure reporting, premium lookup, and interstitial policy. To replace it:

1. Add real landing feature and tests.
2. Replace `HomePage` import/builder in `lib/app/router/app_router.dart`.
3. Remove `lib/features/home/` and matching `test/features/home/`.
4. Remove `exampleActionCompleted`, `completionCount`, and `lastInterstitialAt` only if new feature does not reuse them; update startup/storage tests.
5. Run generated localization, format, fatal analysis, and full tests.

## Tests and CI

One canonical local gate:

```bash
dart run dev/launchkit.dart verify
```

`verify` resolves dependencies, generates localization, checks formatting,
runs fatal analysis, and executes all tests in fail-fast order. CI invokes the
same command rather than maintaining a second list.

Reusable widget tests can build a complete fake provider graph with
`test/support/launchkit_test_harness.dart`. Deterministic app scenarios run
without vendor SDK credentials:

```bash
flutter run --flavor development -t lib/main_harness.dart \
  --dart-define=LAUNCHKIT_HARNESS_SCENARIO=purchase_pending
```

Available scenarios are `first_run`, `ready`, `premium`, `purchase_pending`,
`purchase_error`, and `ad_failure`. Run the app-level smoke path on a connected
emulator/simulator or device:

```bash
dart run dev/launchkit.dart smoke --device <device-id>
```

Android builds when `android/` is retained:

```bash
flutter build apk --debug --flavor development -t lib/main_development.dart
flutter build apk --debug --flavor production -t lib/main_production.dart
```

iOS builds when `ios/` is retained and Xcode simulator runtime is installed:

```bash
flutter build ios --simulator --debug --flavor development -t lib/main_development.dart
flutter build ios --simulator --debug --flavor production -t lib/main_production.dart
```

Tests use memory/fake/no-op services; Firebase, AdMob, stores, and secrets are not required. `.github/workflows/ci.yml` runs the canonical gate and unsigned development/production APK builds for pull requests and pushes; initializer removes Android-only CI steps when Android is not selected. Actions use immutable commit SHAs, and `.github/dependabot.yml` checks them weekly.

<!-- template-only:start -->
## Transactional initializer

Generate outside this repository. Output path must not exist. CLI validates every argument and source file before writing, copies to unique sibling staging, excludes build/IDE/native state plus credential/signing content, rewrites allowlisted text in one pass, runs all quality gates, then uses OS atomic no-replace rename. Failure removes only invocation-owned staging and never deletes target parents or competing output. `--dry-run` performs same preflight without writes or subprocesses.

```bash
dart run tool/init_app.dart \
  --project-name sample_utility \
  --display-name "Sample Utility" \
  --organization com.acme \
  --application-id com.acme.sampleutility \
  --output /tmp/sample_utility \
  --android true \
  --ios true \
  --firebase false \
  --admob false \
  --billing false \
  --localization true \
  --seed-color '#006C4C' \
  --dry-run
```

Remove `--dry-run` to create app. CLI runs `flutter pub get`, `flutter gen-l10n` when enabled, `dart fix --apply`, `dart format .`, fatal `flutter analyze`, and `flutter test`. At least one platform must be selected. All boolean values are explicit `true`/`false`.

PowerShell users can pass same arguments as one line or use PowerShell backticks for line continuation. CLI itself uses Dart process APIs and has no POSIX-shell dependency.

Useful checks:

```bash
dart run tool/init_app.dart --help
flutter test test/tool
```

If `--firebase`, `--admob`, or `--billing` is true, generated config enables relevant seam, but CLI cannot create vendor accounts or credentials. Complete corresponding setup sections before release. Generated projects never inherit local Firebase files, `.env` files, signing keys, service-account credentials, build output, or template-maintainer CLI tests.
<!-- template-only:end -->

## Security and release checklist

Start each release pass with:

```bash
dart run dev/launchkit.dart release-check
```

This rejects known automated blockers such as template identity, default
versioning, Android debug release signing, missing harness metadata, and enabled
AdMob placeholders. It also prints the integration-specific manual gates below.

- Never commit Firebase production config, real production ad unit IDs, keystores/signing properties, service accounts, App Store Connect keys, `.env` files, or tokens.
- Replace debug signing before Android release; configure Apple signing separately.
- Replace privacy/terms URLs, support email, store URLs, production AdMob app/unit IDs, and premium product ID.
- Complete consent, privacy disclosures, data-safety labels, and store metadata.
- Add server receipt validation when local entitlement is insufficient.
- Keep development test ads; `AppConfig.production` rejects official Google test unit IDs.

## Known limits and extension points

- No backend, authentication, GraphQL, generic network API, social login, or server verification.
- No push notifications. Add a `PushService` interface/provider under `core`, Firebase Messaging adapter, bootstrap step, permission/token lifecycle, and fake/no-op tests; keep SDK calls out of widgets.
- No Drift database. Add Drift only when relational/queryable data exceeds typed preferences; place database and repository adapters behind feature-facing interfaces, add schema migrations, and migrate existing persisted keys explicitly.
- No Remote Config, complex design system, Widgetbook, Melos, Fastlane, store deployment automation, or account system.
- Android release currently uses debug signing for credential-free local/CI flavor builds; production publishing requires real release signing.

These omissions are deliberate scope boundaries, not placeholder implementations.
