import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction, SemanticsActionEvent;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/app.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/app/locale/locale_controller.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/app/theme/app_colors.dart';
import 'package:launchkit/app/theme/app_theme.dart';
import 'package:launchkit/app/theme/theme_controller.dart';
import 'package:launchkit/core/storage/fake_key_value_storage.dart';
import 'package:launchkit/core/storage/startup_settings.dart';
import 'package:launchkit/core/widgets/app_button.dart';
import 'package:launchkit/core/widgets/app_dialogs.dart';
import 'package:launchkit/core/widgets/app_empty_view.dart';
import 'package:launchkit/core/widgets/app_error_view.dart';
import 'package:launchkit/core/widgets/app_scaffold.dart';
import 'package:launchkit/core/widgets/app_snackbar.dart';
import 'package:launchkit/core/widgets/async_value_view.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  group('LaunchKitApp', () {
    testWidgets('uses the required router and startup theme and locale', (
      WidgetTester tester,
    ) async {
      final delegate = _TestRouterDelegate(const _LocalizedPage());
      addTearDown(delegate.dispose);
      final routerConfig = RouterConfig<Object>(routerDelegate: delegate);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            startupSettingsProvider.overrideWithValue(
              const StartupSettings(themeMode: 'dark', localeCode: 'ko'),
            ),
            keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
          ],
          child: LaunchKitApp(routerConfig: routerConfig),
        ),
      );
      await tester.pump();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.routerConfig, same(routerConfig));
      expect(app.debugShowCheckedModeBanner, isFalse);
      expect(app.themeMode, ThemeMode.dark);
      expect(app.locale, const Locale('ko'));
      expect(app.supportedLocales, const <Locale>[Locale('en'), Locale('ko')]);
      expect(app.localizationsDelegates, isNotEmpty);
      expect(find.text('런치킷'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.text('런치킷'))).brightness,
        Brightness.dark,
      );
    });

    testWidgets('reacts to theme and locale controller changes', (
      WidgetTester tester,
    ) async {
      final delegate = _TestRouterDelegate(const _LocalizedPage());
      addTearDown(delegate.dispose);
      final routerConfig = RouterConfig<Object>(routerDelegate: delegate);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
          ],
          child: LaunchKitApp(routerConfig: routerConfig),
        ),
      );
      await tester.pump();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(LaunchKitApp)),
      );

      await container
          .read(themeControllerProvider.notifier)
          .setThemeMode(ThemeMode.dark);
      await container
          .read(localeControllerProvider.notifier)
          .setLocale(const Locale('ko'));
      await tester.pump();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(app.locale, const Locale('ko'));
      expect(find.text('런치킷'), findsOneWidget);
    });

    testWidgets('forces English when localization is disabled by config', (
      WidgetTester tester,
    ) async {
      final delegate = _TestRouterDelegate(const _LocalizedPage());
      addTearDown(delegate.dispose);
      final routerConfig = RouterConfig<Object>(routerDelegate: delegate);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWithValue(
              AppConfig.development(localizationEnabled: false),
            ),
            startupSettingsProvider.overrideWithValue(
              const StartupSettings(themeMode: 'system', localeCode: 'ko'),
            ),
            keyValueStorageProvider.overrideWithValue(FakeKeyValueStorage()),
          ],
          child: LaunchKitApp(routerConfig: routerConfig),
        ),
      );
      await tester.pump();

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.locale, const Locale('en'));
      expect(app.supportedLocales, const <Locale>[Locale('en')]);
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('설정'), findsNothing);
    });
  });

  group('AppTheme', () {
    test('builds accessible Material 3 light and dark themes from a seed', () {
      const seed = Color(0xFF006C4C);

      final light = AppTheme.light(seed);
      final dark = AppTheme.dark(seed);
      final platformFontFamily = ThemeData(
        useMaterial3: true,
      ).textTheme.bodyMedium?.fontFamily;

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.scaffoldBackgroundColor, AppColors.lightCanvas);
      expect(dark.scaffoldBackgroundColor, AppColors.darkCanvas);
      expect(light.textTheme.bodyMedium?.fontFamily, platformFontFamily);
      expect(light.textTheme.titleLarge?.fontWeight, FontWeight.w700);
      expect(
        light.filledButtonTheme.style?.minimumSize?.resolve(<WidgetState>{}),
        const Size(0, 48),
      );
      expect(light.colorScheme.primary, isNot(dark.colorScheme.primary));
    });
  });

  group('generated localization catalog', () {
    test('contains both locales and formats future-flow placeholders', () {
      final english = lookupAppLocalizations(const Locale('en'));
      final korean = lookupAppLocalizations(const Locale('ko'));

      expect(AppLocalizations.supportedLocales, const <Locale>[
        Locale('en'),
        Locale('ko'),
      ]);
      expect(english.homeCompletionCount(0), 'No actions completed');
      expect(english.homeCompletionCount(1), '1 action completed');
      expect(english.homeCompletionCount(4), '4 actions completed');
      expect(
        english.settingsVersionAndBuild('1.2.3', '45'),
        'Version 1.2.3 (45)',
      );
      expect(english.premiumPrice(r'$2.99'), r'$2.99 one-time');
      expect(korean.debugEnvironmentValue('development'), '환경: development');
    });

    test('keeps ARB key parity and the complete placeholder contract', () {
      final english = _readArb('lib/l10n/app_en.arb');
      final korean = _readArb('lib/l10n/app_ko.arb');
      final englishKeys = _messageKeys(english);
      final koreanKeys = _messageKeys(korean);

      expect(englishKeys, hasLength(190));
      expect(koreanKeys, hasLength(190));
      expect(koreanKeys, englishKeys);

      final englishParameterizedKeys = _parameterizedMessageKeys(
        english,
        englishKeys,
      );
      final koreanParameterizedKeys = _parameterizedMessageKeys(
        korean,
        koreanKeys,
      );
      expect(englishParameterizedKeys, hasLength(13));
      expect(koreanParameterizedKeys, englishParameterizedKeys);

      for (final key in englishParameterizedKeys) {
        final englishPlaceholders = _placeholderNames(english[key]! as String);
        final koreanPlaceholders = _placeholderNames(korean[key]! as String);
        expect(
          koreanPlaceholders,
          englishPlaceholders,
          reason: '$key must use the same placeholders in both locales.',
        );

        final metadata = english['@$key'];
        expect(
          metadata,
          isA<Map<String, dynamic>>(),
          reason: '$key must have template metadata.',
        );
        final messageMetadata = metadata! as Map<String, dynamic>;
        expect(
          (messageMetadata['description']! as String).trim(),
          isNotEmpty,
          reason: '$key must describe the parameterized message.',
        );
        final placeholderMetadata =
            messageMetadata['placeholders']! as Map<String, dynamic>;
        expect(
          placeholderMetadata.keys.toSet(),
          englishPlaceholders,
          reason: '$key metadata must describe every placeholder exactly.',
        );

        for (final placeholder in englishPlaceholders) {
          final details =
              placeholderMetadata[placeholder]! as Map<String, dynamic>;
          expect(
            (details['type']! as String).trim(),
            isNotEmpty,
            reason: '$key.$placeholder must declare a type.',
          );
          expect(
            (details['description']! as String).trim(),
            isNotEmpty,
            reason: '$key.$placeholder must have a description.',
          );
        }
      }
    });
  });

  group('common widgets', () {
    testWidgets('button preserves native semantics and text scaling', (
      WidgetTester tester,
    ) async {
      var presses = 0;

      await tester.pumpWidget(
        _materialApp(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: AppScaffold(
              title: 'Workbench',
              body: AppButton(
                label: 'Complete action',
                semanticLabel: 'Complete the example action',
                onPressed: () => presses += 1,
              ),
            ),
          ),
        ),
      );

      expect(find.text('Workbench'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Complete the example action'),
        findsOneWidget,
      );
      final labelContext = tester.element(find.text('Complete action'));
      expect(MediaQuery.textScalerOf(labelContext).scale(10), 20);

      final enabledNode = tester.getSemantics(
        find.bySemanticsLabel('Complete the example action'),
      );
      final enabledData = enabledNode.getSemanticsData();
      expect(enabledData.flagsCollection.isButton, isTrue);
      expect(enabledData.hasAction(SemanticsAction.tap), isTrue);
      tester.binding.performSemanticsAction(
        SemanticsActionEvent(
          type: SemanticsAction.tap,
          nodeId: enabledNode.id,
          viewId: tester.view.viewId,
        ),
      );
      await tester.pump();
      expect(presses, 1);

      await tester.pumpWidget(
        _materialApp(
          AppButton(
            label: 'Complete action',
            loadingSemanticLabel: 'Completing action',
            isLoading: true,
            onPressed: () => presses += 1,
          ),
        ),
      );
      final loadingData = tester
          .getSemantics(find.bySemanticsLabel('Completing action'))
          .getSemanticsData();
      expect(loadingData.flagsCollection.isButton, isTrue);
      expect(loadingData.hasAction(SemanticsAction.tap), isFalse);

      await tester.pumpWidget(
        _materialApp(
          const AppButton(label: 'Unavailable action', onPressed: null),
        ),
      );
      final disabledData = tester
          .getSemantics(find.bySemanticsLabel('Unavailable action'))
          .getSemanticsData();
      expect(disabledData.flagsCollection.isButton, isTrue);
      expect(disabledData.hasAction(SemanticsAction.tap), isFalse);
    });

    testWidgets('error and empty views expose optional recovery actions', (
      WidgetTester tester,
    ) async {
      var retries = 0;

      await tester.pumpWidget(
        _materialApp(
          AppErrorView(
            message: 'Could not load',
            retryLabel: 'Retry',
            onRetry: () => retries += 1,
          ),
        ),
      );
      expect(find.text('Could not load'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retries, 1);

      await tester.pumpWidget(
        _materialApp(
          const AppEmptyView(
            title: 'Nothing here',
            message: 'Complete an action to get started.',
          ),
        ),
      );
      expect(find.text('Nothing here'), findsOneWidget);
      expect(find.text('Complete an action to get started.'), findsOneWidget);
    });

    testWidgets('dialogs and snackbars use localized caller labels', (
      WidgetTester tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        _materialApp(
          Builder(
            builder: (BuildContext buildContext) {
              context = buildContext;
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      final confirmation = AppDialogs.showConfirmation(
        context: context,
        title: 'Reset data?',
        message: 'This cannot be undone.',
        confirmLabel: 'Reset',
        cancelLabel: 'Cancel',
      );
      await tester.pumpAndSettle();
      expect(find.text('Reset data?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await confirmation, isFalse);

      AppSnackbar.show(context, message: 'Saved');
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('error snackbar uses the error container color pair', (
      WidgetTester tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        _materialApp(
          Builder(
            builder: (BuildContext buildContext) {
              context = buildContext;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final colorScheme = Theme.of(context).colorScheme;

      AppSnackbar.show(
        context,
        message: 'Could not save',
        actionLabel: 'Retry',
        onAction: () {},
        isError: true,
      );
      await tester.pump();

      final snackbar = tester.widget<SnackBar>(find.byType(SnackBar));
      final content = snackbar.content as Text;
      expect(snackbar.backgroundColor, colorScheme.errorContainer);
      expect(content.style?.color, colorScheme.onErrorContainer);
      expect(snackbar.action?.textColor, colorScheme.onErrorContainer);
      expect(snackbar.action?.disabledTextColor, colorScheme.onErrorContainer);
    });

    testWidgets('AsyncValueView renders data, loading, and safe error states', (
      WidgetTester tester,
    ) async {
      Widget view(AsyncValue<int> value) {
        return _materialApp(
          AsyncValueView<int>(
            value: value,
            data: (int count) => Text('Count: $count'),
            loadingLabel: 'Loading count',
            errorMessage: 'Count unavailable',
            retryLabel: 'Try again',
            onRetry: () {},
          ),
        );
      }

      await tester.pumpWidget(view(const AsyncValue<int>.loading()));
      expect(find.text('Loading count'), findsOneWidget);

      await tester.pumpWidget(view(const AsyncValue<int>.data(3)));
      expect(find.text('Count: 3'), findsOneWidget);

      await tester.pumpWidget(
        view(
          AsyncValue<int>.error(StateError('private detail'), StackTrace.empty),
        ),
      );
      expect(find.text('Count unavailable'), findsOneWidget);
      expect(find.textContaining('private detail'), findsNothing);
    });
  });
}

Widget _materialApp(Widget home) {
  return MaterialApp(home: Scaffold(body: home));
}

Map<String, dynamic> _readArb(String path) {
  return jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
}

Set<String> _messageKeys(Map<String, dynamic> arb) {
  return arb.keys.where((String key) => !key.startsWith('@')).toSet();
}

Set<String> _parameterizedMessageKeys(
  Map<String, dynamic> arb,
  Set<String> messageKeys,
) {
  return <String>{
    for (final key in messageKeys)
      if (_placeholderNames(arb[key]! as String).isNotEmpty) key,
  };
}

Set<String> _placeholderNames(String message) {
  final placeholderPattern = RegExp(r'\{([A-Za-z][A-Za-z0-9_]*)(?:,|\})');
  return placeholderPattern
      .allMatches(message)
      .map((RegExpMatch match) => match.group(1)!)
      .toSet();
}

final class _TestRouterDelegate extends RouterDelegate<Object>
    with ChangeNotifier {
  _TestRouterDelegate(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => child;

  @override
  Future<bool> popRoute() => SynchronousFuture<bool>(false);

  @override
  Future<void> setNewRoutePath(Object configuration) =>
      SynchronousFuture<void>(null);
}

final class _LocalizedPage extends StatelessWidget {
  const _LocalizedPage();

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return Scaffold(
      body: Column(
        children: <Widget>[
          Text(localizations.appTitle),
          Text(localizations.settingsTitle),
        ],
      ),
    );
  }
}
