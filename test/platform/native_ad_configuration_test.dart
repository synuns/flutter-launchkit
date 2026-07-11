import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _androidTestAppId = 'ca-app-pub-3940256099942544~3347511713';
const _iosTestAppId = 'ca-app-pub-3940256099942544~1458002511';
const _productionPlaceholderAppId = 'ca-app-pub-0000000000000000~0000000000';
const _googleSkAdNetworkId = 'cstr6suwn9.skadnetwork';
const _officialSkAdNetworkIds = <String>{
  _googleSkAdNetworkId,
  '4fzdc2evr5.skadnetwork',
  '2fnua5tdw4.skadnetwork',
  'ydx93a7ass.skadnetwork',
  'p78axxw29g.skadnetwork',
  'v72qych5uu.skadnetwork',
  'ludvb6z3bs.skadnetwork',
  'cp8zw746q7.skadnetwork',
  '3sh42y64q3.skadnetwork',
  'c6k4g5qg8m.skadnetwork',
  's39g8k73mm.skadnetwork',
  'wg4vff78zm.skadnetwork',
  '3qy4746246.skadnetwork',
  'f38h382jlk.skadnetwork',
  'hs6bdukanm.skadnetwork',
  'mlmmfzh3r3.skadnetwork',
  'v4nxqhlyqp.skadnetwork',
  'wzmmz9fp6w.skadnetwork',
  'su67r6k2v3.skadnetwork',
  'yclnxrl5pm.skadnetwork',
  't38b2kh725.skadnetwork',
  '7ug5zh24hu.skadnetwork',
  'gta9lk7p23.skadnetwork',
  'vutu7akeur.skadnetwork',
  'y5ghdn5j9k.skadnetwork',
  'v9wttpbfk9.skadnetwork',
  'n38lu8286q.skadnetwork',
  '47vhws6wlr.skadnetwork',
  'kbd757ywx3.skadnetwork',
  '9t245vhmpl.skadnetwork',
  'a2p9lx4jpn.skadnetwork',
  '22mmun2rn5.skadnetwork',
  '44jx6755aq.skadnetwork',
  'k674qkevps.skadnetwork',
  '4468km3ulz.skadnetwork',
  '2u9pt9hc89.skadnetwork',
  '8s468mfl3y.skadnetwork',
  'klf5c3l5u5.skadnetwork',
  'ppxm28t8ap.skadnetwork',
  'kbmxgpxpgc.skadnetwork',
  'uw77j35x4d.skadnetwork',
  '578prtvx9j.skadnetwork',
  '4dzt52r2t5.skadnetwork',
  'tl55sbb4fm.skadnetwork',
  'c3frkrj4fj.skadnetwork',
  'e5fvkxwrpn.skadnetwork',
  '8c4e2ghe7u.skadnetwork',
  '3rd42ekr43.skadnetwork',
  '97r2b46745.skadnetwork',
  '3qcr597p9d.skadnetwork',
};

void main() {
  final androidDirectory = Directory('android');
  if (androidDirectory.existsSync()) {
    group('Android AdMob native configuration', () {
      test('selects app ID through a flavor placeholder', () {
        final manifest = File(
          'android/app/src/main/AndroidManifest.xml',
        ).readAsStringSync();
        final gradle = File('android/app/build.gradle.kts').readAsStringSync();

        expect(manifest, contains(r'android:value="${admobAppId}"'));
        expect(gradle, contains('manifestPlaceholders["admobAppId"]'));
        expect(gradle, contains(_androidTestAppId));
        expect(gradle, contains(_productionPlaceholderAppId));
        expect(
          _flavorBlock(gradle, 'production'),
          isNot(contains(_androidTestAppId)),
        );
      });
    });
  }

  final iosDirectory = Directory('ios');
  if (iosDirectory.existsSync()) {
    group('iOS AdMob native configuration', () {
      test('selects app ID through each flavor xcconfig', () {
        final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
        expect(infoPlist, contains('<string>\$(ADMOB_APP_ID)</string>'));

        for (final mode in <String>['Debug', 'Profile', 'Release']) {
          final development = File(
            'ios/Flutter/$mode-development.xcconfig',
          ).readAsStringSync();
          final production = File(
            'ios/Flutter/$mode-production.xcconfig',
          ).readAsStringSync();

          expect(development, contains('ADMOB_APP_ID = $_iosTestAppId'));
          expect(
            production,
            contains('ADMOB_APP_ID = $_productionPlaceholderAppId'),
          );
          expect(production, isNot(contains(_iosTestAppId)));
        }
      });

      test('pins each flavor to its matching Dart entry point', () {
        for (final mode in <String>['Debug', 'Profile', 'Release']) {
          final development = File(
            'ios/Flutter/$mode-development.xcconfig',
          ).readAsStringSync();
          final production = File(
            'ios/Flutter/$mode-production.xcconfig',
          ).readAsStringSync();

          expect(
            development,
            contains('FLUTTER_TARGET = lib/main_development.dart'),
          );
          expect(
            production,
            contains('FLUTTER_TARGET = lib/main_production.dart'),
          );
        }
      });

      test('declares the current Google and buyer SKAdNetwork IDs', () {
        final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
        final items = RegExp(
          r'<key>SKAdNetworkItems</key>\s*<array>([\s\S]*?)</array>',
        ).firstMatch(infoPlist);

        expect(
          items,
          isNotNull,
          reason: 'SKAdNetworkItems must be configured.',
        );

        final identifiers =
            RegExp(
                  r'<key>SKAdNetworkIdentifier</key>\s*<string>([^<]+)</string>',
                )
                .allMatches(items!.group(1)!)
                .map((match) => match.group(1)!)
                .toList(growable: false);

        expect(identifiers, hasLength(_officialSkAdNetworkIds.length));
        expect(identifiers.toSet(), _officialSkAdNetworkIds);
        expect(identifiers.toSet(), hasLength(identifiers.length));
      });

      test('keeps a real hosted native configuration test', () {
        final nativeTest = File(
          'ios/RunnerTests/RunnerTests.swift',
        ).readAsStringSync();

        expect(nativeTest, isNot(contains('func testExample()')));
        expect(nativeTest, contains('func testAdMobConfiguration()'));
        expect(nativeTest, contains('Bundle.main.infoDictionary'));
        expect(nativeTest, contains(_googleSkAdNetworkId));
        expect(nativeTest, contains('XCTAssertEqual(identifierSet.count'));
      });
    });
  }
}

String _flavorBlock(String gradle, String flavor) {
  final start = gradle.indexOf('create("$flavor")');
  if (start < 0) {
    return '';
  }
  final nextFlavor = gradle.indexOf('create("', start + 1);
  return gradle.substring(start, nextFlavor < 0 ? gradle.length : nextFlavor);
}
