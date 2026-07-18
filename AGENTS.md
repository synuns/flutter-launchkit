# LaunchKit agent guide

This repository is a Flutter 3.44.4 starter. Keep generated apps runnable without
Firebase credentials, ad accounts, store products, or signing secrets.

## Start here

- Run `dart run dev/launchkit.dart doctor` before changing the project.
- Run `dart run dev/launchkit.dart verify` before handing work off.
- Read `ARCHITECTURE.md` before changing dependency direction.
- Treat `.launchkit.json` as the machine-readable record of selected platforms
  and integrations.

## Architecture boundaries

- Widgets render state and forward intent; controllers coordinate behavior.
- Features depend on app providers and core interfaces. Core never depends on
  features.
- Firebase, ads, billing, storage, and platform plugins stay behind interfaces.
- Tests use memory, fake, or no-op implementations. Never require credentials.
- Keep development and production application IDs, config, and safety rules
  separate.

## Harnesses

- Use `test/support/launchkit_test_harness.dart` for widget and controller tests.
- Use `lib/main_harness.dart` for deterministic manual scenarios. Example:
  `flutter run --flavor development -t lib/main_harness.dart --dart-define=LAUNCHKIT_HARNESS_SCENARIO=purchase_pending`.
- Supported runtime scenarios are `first_run`, `ready`, `premium`,
  `purchase_pending`, `purchase_error`, and `ad_failure`.
- Run `dart run dev/launchkit.dart smoke --device <device-id>` for the app-level
  navigation smoke test.
- Run `dart run dev/launchkit.dart release-check` before store release work.

## Completion contract

Add a focused failing test first, make the smallest behavior change, update
documentation for public commands or boundaries, and finish with the full
`verify` command. For retained native platforms, also build development and
production entrypoints. Report unavailable SDKs or signing dependencies as
environment blockers; do not call them passing.

<!-- template-only:start -->
## Template maintainer note

Changes under `tool/` also require `flutter test test/tool` and a generated-app
inspection. Preserve transactional generation, credential exclusions, and
platform pruning.
<!-- template-only:end -->
