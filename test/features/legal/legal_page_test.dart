import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/platform/app_info.dart';
import 'package:launchkit/features/legal/legal_page.dart';
import 'package:launchkit/l10n/generated/app_localizations.dart';

void main() {
  final privacyUri = Uri.parse('https://example.com/privacy');
  final termsUri = Uri.parse('https://example.com/terms');

  testWidgets('shows localized privacy content and opens its configured URL', (
    WidgetTester tester,
  ) async {
    Uri? openedUri;

    await _pumpLegalPage(
      tester,
      LegalPage(
        document: LegalDocument.privacyPolicy,
        target: privacyUri,
        onOpen: (Uri uri) async {
          openedUri = uri;
          return true;
        },
      ),
    );

    expect(find.text('Privacy policy'), findsWidgets);
    expect(
      find.text(
        'Review how this app handles data in the published privacy policy.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(LegalPage.openButtonKey));
    await tester.pump();

    expect(openedUri, privacyUri);
  });

  testWidgets('shows localized terms content and opens its configured URL', (
    WidgetTester tester,
  ) async {
    Uri? openedUri;

    await _pumpLegalPage(
      tester,
      LegalPage(
        document: LegalDocument.termsOfService,
        target: termsUri,
        onOpen: (Uri uri) async {
          openedUri = uri;
          return true;
        },
      ),
    );

    expect(find.text('Terms of service'), findsWidgets);
    expect(
      find.text('Review the terms that apply when using this app.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(LegalPage.openButtonKey));
    await tester.pump();

    expect(openedUri, termsUri);
  });

  testWidgets(
    'shows a localized failure when the open callback returns false',
    (WidgetTester tester) async {
      await _pumpLegalPage(
        tester,
        LegalPage(
          document: LegalDocument.privacyPolicy,
          target: privacyUri,
          onOpen: (Uri uri) async => false,
        ),
      );

      await tester.tap(find.byKey(LegalPage.openButtonKey));
      await tester.pump();

      expect(find.text('Could not open the destination.'), findsOneWidget);
    },
  );

  testWidgets('handles an exception from the open callback', (
    WidgetTester tester,
  ) async {
    await _pumpLegalPage(
      tester,
      LegalPage(
        document: LegalDocument.termsOfService,
        target: termsUri,
        onOpen: (Uri uri) async => throw StateError('failed'),
      ),
    );

    await tester.tap(find.byKey(LegalPage.openButtonKey));
    await tester.pump();

    expect(find.text('Could not open the destination.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('safely disables opening when no target is configured', (
    WidgetTester tester,
  ) async {
    var openCount = 0;
    await _pumpLegalPage(
      tester,
      LegalPage(
        document: LegalDocument.privacyPolicy,
        target: null,
        onOpen: (Uri uri) async {
          openCount += 1;
          return true;
        },
      ),
    );

    expect(find.text('This destination is not configured.'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.byKey(LegalPage.openButtonKey),
    );
    expect(button.onPressed, isNull);

    await tester.tap(find.byKey(LegalPage.openButtonKey));
    await tester.pump();

    expect(openCount, 0);
  });

  testWidgets('remains scrollable and accessible with large text', (
    WidgetTester tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(360, 300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pumpLegalPage(
      tester,
      LegalPage(
        document: LegalDocument.privacyPolicy,
        target: privacyUri,
        onOpen: (Uri uri) async => true,
      ),
      textScaler: const TextScaler.linear(2),
    );

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(
      tester
          .getSemantics(find.byKey(LegalPage.openButtonKey))
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('uses Flutter LicensePage with localized app metadata', (
    WidgetTester tester,
  ) async {
    await _pumpLegalPage(
      tester,
      const AppLicensesPage(
        appInfo: AppInfo(
          appName: 'LaunchKit',
          packageName: 'com.example.launchkit',
          version: '1.2.3',
          buildNumber: '45',
        ),
      ),
    );

    final licensePage = tester.widget<LicensePage>(find.byType(LicensePage));
    expect(licensePage.applicationName, 'LaunchKit');
    expect(licensePage.applicationVersion, 'Version 1.2.3 (45)');
    expect(
      tester
          .widget<Title>(
            find.descendant(
              of: find.byType(AppLicensesPage),
              matching: find.byType(Title),
            ),
          )
          .title,
      'Open-source licenses',
    );
  });
}

Future<void> _pumpLegalPage(
  WidgetTester tester,
  Widget page, {
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: (BuildContext context, Widget? child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: textScaler),
          child: child!,
        );
      },
      home: page,
    ),
  );
}
