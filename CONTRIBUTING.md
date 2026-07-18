# Contributing

## Setup

Use Flutter 3.44.4 / Dart 3.12.2.

```bash
dart run dev/launchkit.dart doctor
dart run dev/launchkit.dart verify
flutter run --flavor development -t lib/main_development.dart
```

Read `ARCHITECTURE.md` before changing dependency boundaries.

## Change workflow

1. Add focused failing test for behavior or regression.
2. Make smallest implementation that satisfies full behavior.
3. Run related tests and fatal analysis while iterating.
4. Update README/architecture when commands, config, routes, public seams, or integration behavior change.
5. Run full gate before handoff.

Keep feature widgets presentation-only. Put persistence, analytics, ads, billing, and failure coordination in controllers. Keep plugin calls behind `core` interfaces. Use Riverpod overrides with memory/fake/no-op implementations in tests.

Small feature can remain a page/controller/state folder. Split layers only for multiple flows, real repositories, or reusable domain rules. Do not add generic network/database abstractions without a consumer.

## Localization

Add each key and compatible placeholders to both `lib/l10n/app_en.arb` and `app_ko.arb`, then run:

```bash
flutter gen-l10n
```

Never hand-edit `lib/l10n/generated` files. Add widget coverage for changed user-visible copy or locale behavior.

<!-- template-only:start -->
## Initializer changes

Changes under `tool/` need parser/generator regressions plus generated-output verification:

```bash
flutter test test/tool
dart run tool/init_app.dart --help
```

Preserve transactional invariants: complete preflight before writes, unique owned staging, OS atomic no-replace publication, exact cleanup ownership, byte-safe copying, deterministic allowlisted transformations, content/path credential exclusions, and no shell-specific commands. Test output outside repository.
<!-- template-only:end -->

## Native and security changes

Keep development/production application IDs, display names, schemes, and AdMob app IDs separate. Development must use official test ads; production must not accept test unit IDs. CI must stay credential-free.

Keep Android Google Services and Crashlytics plugins conditional: apply them only with one root `google-services.json` or both development/production flavor files. Never make baseline CI depend on ignored vendor configuration.

Never commit Firebase production config, live ad unit IDs, keystores, signing properties, service-account credentials, App Store Connect keys, `.env` files, or tokens. Use ignored local files and CI secret storage.

## Required gate

```bash
dart run dev/launchkit.dart verify
```

Use `LaunchKitTestHarness` from `test/support/launchkit_test_harness.dart` for a
complete fake provider graph. For cross-screen changes, also run
`dart run dev/launchkit.dart smoke --device <device-id>` against a connected
target. Before a release candidate, run `dart run dev/launchkit.dart
release-check` and complete every printed manual gate.

When `android/` is retained and Java/Android SDK exist, build both entrypoints:

```bash
flutter build apk --debug --flavor development -t lib/main_development.dart
flutter build apk --debug --flavor production -t lib/main_production.dart
```

When `ios/` and Xcode simulator runtime exist, build both iOS simulator flavors. Report environment blockers exactly; do not treat unavailable SDK as passing build.
