import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/ads/stable_banner_ad.dart';

void main() {
  testWidgets('loading reserves the configured banner height', (
    WidgetTester tester,
  ) async {
    final handle = FakeBannerAdHandle(height: 54);

    await tester.pumpWidget(_host(handle: handle));

    expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);
    expect(tester.getSize(find.byKey(StableBannerAd.slotKey)).height, 54);
    expect(find.byKey(const Key('fake-ad-content')), findsNothing);
  });

  testWidgets('loaded state renders handle content inside the same height', (
    WidgetTester tester,
  ) async {
    final handle = FakeBannerAdHandle(
      height: 54,
      child: const SizedBox(key: Key('fake-ad-content')),
    );
    await tester.pumpWidget(_host(handle: handle));

    handle.setState(BannerAdState.loaded);
    await tester.pump();

    expect(find.byKey(const Key('fake-ad-content')), findsOneWidget);
    expect(tester.getSize(find.byKey(StableBannerAd.slotKey)).height, 54);
  });

  testWidgets('failure removes content but retains the fixed height', (
    WidgetTester tester,
  ) async {
    final handle = FakeBannerAdHandle(
      initialState: BannerAdState.failed,
      height: 54,
      child: const SizedBox(key: Key('fake-ad-content')),
    );

    await tester.pumpWidget(_host(handle: handle));

    expect(find.byKey(const Key('fake-ad-content')), findsNothing);
    expect(find.byKey(StableBannerAd.slotKey), findsOneWidget);
    expect(tester.getSize(find.byKey(StableBannerAd.slotKey)).height, 54);
  });

  testWidgets('premium removes the banner slot before layout', (
    WidgetTester tester,
  ) async {
    final handle = FakeBannerAdHandle(
      initialState: BannerAdState.loaded,
      child: const SizedBox(key: Key('fake-ad-content')),
    );

    await tester.pumpWidget(_host(handle: handle, isPremium: true));

    expect(find.byKey(StableBannerAd.slotKey), findsNothing);
    expect(find.byKey(const Key('fake-ad-content')), findsNothing);
    expect(tester.getSize(find.byType(StableBannerAd)).height, 0);
  });

  testWidgets('disabled ads remove the banner slot before layout', (
    WidgetTester tester,
  ) async {
    final handle = FakeBannerAdHandle(
      initialState: BannerAdState.loaded,
      child: const SizedBox(key: Key('fake-ad-content')),
    );

    await tester.pumpWidget(_host(handle: handle, enabled: false));

    expect(find.byKey(StableBannerAd.slotKey), findsNothing);
    expect(find.byKey(const Key('fake-ad-content')), findsNothing);
    expect(tester.getSize(find.byType(StableBannerAd)).height, 0);
  });

  testWidgets('missing handle is treated as disabled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());

    expect(find.byKey(StableBannerAd.slotKey), findsNothing);
    expect(tester.getSize(find.byType(StableBannerAd)).height, 0);
  });
}

Widget _host({
  FakeBannerAdHandle? handle,
  bool isPremium = false,
  bool enabled = true,
}) {
  return MaterialApp(
    home: Scaffold(
      body: Column(
        children: <Widget>[
          const Expanded(child: SizedBox()),
          StableBannerAd(
            enabled: enabled,
            isPremium: isPremium,
            handle: handle,
          ),
        ],
      ),
    ),
  );
}
