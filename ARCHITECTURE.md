# Architecture

LaunchKit uses feature-first presentation over small dependency-injected core services. Goal: repeatable mobile app seams without turning starter into framework.

```text
main_{environment}
  -> immutable AppConfig
  -> runLaunchKit / bootstrapApplication
  -> ProviderScope overrides
  -> go_router
  -> feature page -> controller -> core interface -> SDK adapter
```

`main_harness` is a development-only sibling entrypoint. It composes the real
router and UI with deterministic fake services selected by a named scenario;
it never changes production bootstrap behavior. `.launchkit.json` records the
generated app's platforms and optional integrations for repository tooling.

## Dependency rules

- `app` composes configuration, bootstrap, providers, theme, locale, and routes.
- `features` may read `app` providers and depend on `core` interfaces/models.
- `core` contains reusable boundaries and must not import features.
- Widgets do not call Firebase, Google Mobile Ads, SharedPreferences, billing, package-info, or URL Launcher plugins.
- Controllers own commands, persistence, analytics, and error mapping. Widgets render state and forward user intent.
- Native folders own platform identifiers, flavors, permissions, and SDK app IDs.

Package adapters exist only where replacement or test isolation matters: storage, analytics, crash reporting, ads, billing, app info, and external links. Pure app-only code stays concrete.

## Bootstrap and failure isolation

`AppConfig` is immutable and environment-specific. Development enforces `.dev` identity, test ads, and debug logging. Production rejects test-ad mode and official Google test unit IDs.

Bootstrap order:

1. Initialize storage and load one `StartupSettings` snapshot.
2. Load package metadata.
3. Initialize optional Firebase.
4. Initialize Analytics and Crashlytics only after Firebase succeeds.
5. Initialize ads independently.
6. Log app-open event.
7. Mount app with provider overrides.

Each step records `succeeded`, `disabled`, or `degraded`. Storage falls back to memory; optional integrations fall back to no-op services. One failed integration does not block later independent steps. Active crash reporter receives Flutter, platform, and zoned errors. Bootstrapped ads and global handlers are disposed/restored with app root.

## State and persistence

`StartupSettings` performs one typed startup read for onboarding, theme, locale, example counters, ad cooldown, cached premium, and development override. Riverpod controllers then expose runtime state and persist mutations through `KeyValueStorage`.

- `Notifier`: synchronous state such as theme, locale, onboarding flag, home state, and debug override.
- `AsyncNotifier`: store product/entitlement lifecycle.
- Explicit command futures prevent duplicate purchase, restore, and example actions.
- Typed keys validate stored values and centralize schema names.

SharedPreferences is intentionally limited to small key/value state. Relational or queryable feature data belongs behind a future repository/Drift adapter with explicit migrations.

## Navigation and environment surface

Routes and paths are centralized in `app/router`. Redirect logic reads persisted onboarding completion. Development config adds `/debug` and settings link; production config omits both. Unknown locations render localized recovery UI.

Pages receive navigation callbacks or use centralized route paths. They do not instantiate routers or platform services.

## Observability

Event names and parameter keys live in `analytics_events.dart`. Controllers log semantic events through `AnalyticsService`; fake/no-op/Firebase adapters share contract. Controller failures log through `AppLogger` and, where actionable, forward non-fatal errors through `CrashReporter`.

Firebase initialization accepts injected or production build-defined `FirebaseOptions`; Android vendor plugins apply only when a complete native config is present. Missing/invalid configuration degrades Analytics and Crashlytics to no-op adapters, keeping credential-free development and tests available.

## Ads and premium

`AdService` owns SDK lifecycle, loading, presentation, callbacks, and analytics impressions. `AdDisplayPolicy` is pure eligibility logic. It has no SDK dependency.

`BillingService` owns product query, purchase update stream, purchase/restore commands, acknowledgement/completion, and cached entitlement. `effectivePremiumProvider` is sole feature-facing entitlement selector. Ads read effective premium state; ads never depend on billing service.

Development premium override is persisted and environment-gated. Production ignores override. Local entitlement is not security proof; server verification must replace authority for valuable/account-bound benefits.

## Feature shape

Small feature stays flat:

```text
features/example/
  example_page.dart
  example_controller.dart
  example_state.dart       # only when state merits named type
```

Split presentation/application/domain/data only after multiple flows, repositories, or independently reusable domain rules appear. Add platform adapters under `core`, not inside widgets. Every controller/service gets focused unit tests; user-visible states and interactions get widget tests.

Home is removable sample showing persisted state, analytics, crash isolation, premium gating, and ad policy. Onboarding, settings, legal, premium, and debug are starter infrastructure.

Shared tests use `LaunchKitTestHarness` to construct one complete provider
graph. Feature tests may override individual fake states after construction but
should not duplicate the app-wide dependency list. The integration smoke test
uses `LaunchKitHarnessApp` so navigation and page composition exercise the same
scenario definitions as manual runs.

## Extension seams

- Push: `core/push` interface + Firebase Messaging adapter + fake/no-op + bootstrap/provider boundary.
- Drift: database under `core` or feature data adapter; repository interface exposed to feature; schema and key migration tests required.
- Server entitlement: backend verification client behind billing/entitlement boundary; client cache becomes non-authoritative.
- New optional SDK: config flag, bootstrap step, interface, no-op/fake/real adapter, diagnostics, tests, and docs.

Avoid adding generic networking, repositories, or abstraction layers until a real feature needs them.
