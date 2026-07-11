import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:launchkit/app/config/app_config.dart';
import 'package:launchkit/core/ads/ad_models.dart';
import 'package:launchkit/core/ads/ad_service.dart';
import 'package:launchkit/core/ads/fake_ad_service.dart';
import 'package:launchkit/core/ads/google_mobile_ads_service.dart';
import 'package:launchkit/core/ads/no_op_ad_service.dart';
import 'package:launchkit/core/analytics/analytics_events.dart';
import 'package:launchkit/core/analytics/fake_analytics_service.dart';

void main() {
  group('FakeAdService', () {
    test('preload, readiness, and show use one interstitial', () async {
      final service = FakeAdService();

      expect(service.isInterstitialReady, isFalse);
      expect(
        await service.showInterstitial(placement: 'completion'),
        AdShowResult.notReady,
      );

      await service.preloadInterstitial();

      expect(service.isInterstitialReady, isTrue);
      expect(
        await service.showInterstitial(placement: 'completion'),
        AdShowResult.shown,
      );
      expect(service.isInterstitialReady, isFalse);
      expect(service.interstitialShowCount, 1);
    });

    test('queued load failures leave the requested format not ready', () async {
      final service = FakeAdService()
        ..queueInterstitialLoadFailure()
        ..queueRewardedLoadFailure();

      await service.preloadInterstitial();
      await service.preloadRewarded();

      expect(service.isInterstitialReady, isFalse);
      expect(service.isRewardedReady, isFalse);
      expect(service.interstitialLoadFailureCount, 1);
      expect(service.rewardedLoadFailureCount, 1);
    });

    test('queued show failure consumes readiness without throwing', () async {
      final service = FakeAdService()..queueInterstitialShowFailure();
      await service.preloadInterstitial();

      final result = await service.showInterstitial(placement: 'completion');

      expect(result, AdShowResult.failed);
      expect(service.isInterstitialReady, isFalse);
      expect(service.interstitialShowFailureCount, 1);
    });

    test('rewarded success invokes reward and records analytics', () async {
      final analytics = FakeAnalyticsService();
      final service = FakeAdService(analytics: analytics);
      final rewards = <AdReward>[];
      await service.preloadRewarded();

      final result = await service.showRewarded(
        placement: 'debug',
        onReward: rewards.add,
      );

      expect(result, AdShowResult.shown);
      expect(rewards, const <AdReward>[AdReward(type: 'fake', amount: 1)]);
      expect(analytics.events.map((event) => event.name), <String>[
        AnalyticsEvents.adImpression,
        AnalyticsEvents.rewardedAdCompleted,
      ]);
      expect(analytics.events.first.parameters, <String, Object>{
        AnalyticsParameters.adFormat: AdFormat.rewarded.name,
        AnalyticsParameters.placement: 'debug',
      });
    });

    test('interstitial success records one impression event', () async {
      final analytics = FakeAnalyticsService();
      final service = FakeAdService(analytics: analytics);
      await service.preloadInterstitial();

      await service.showInterstitial(placement: 'completion');

      expect(analytics.events, hasLength(1));
      expect(analytics.events.single.name, AnalyticsEvents.adImpression);
      expect(analytics.events.single.parameters, <String, Object>{
        AnalyticsParameters.adFormat: AdFormat.interstitial.name,
        AnalyticsParameters.placement: 'completion',
      });
    });

    test('dispose clears readiness and disposes created banners', () async {
      final service = FakeAdService();
      final banner = service.createBannerHandle(placement: 'home');
      await service.preloadInterstitial();
      await service.preloadRewarded();

      await service.dispose();
      await service.dispose();

      expect(service.isEnabled, isFalse);
      expect(service.isInterstitialReady, isFalse);
      expect(service.isRewardedReady, isFalse);
      expect(service.disposalCount, 1);
      expect(banner.isDisposed, isTrue);
      expect(
        await service.showInterstitial(placement: 'completion'),
        AdShowResult.disabled,
      );
    });
  });

  test('NoOpAdService always completes with disabled results', () async {
    const service = NoOpAdService();
    var rewarded = false;

    await service.initialize();
    await service.preloadInterstitial();
    await service.preloadRewarded();

    expect(service.isEnabled, isFalse);
    expect(service.createBannerHandle(placement: 'home'), isNull);
    expect(service.isInterstitialReady, isFalse);
    expect(service.isRewardedReady, isFalse);
    expect(
      await service.showInterstitial(placement: 'completion'),
      AdShowResult.disabled,
    );
    expect(
      await service.showRewarded(
        placement: 'debug',
        onReward: (_) => rewarded = true,
      ),
      AdShowResult.disabled,
    );
    expect(rewarded, isFalse);
    await service.dispose();
  });

  group('GoogleMobileAdsService', () {
    final platformCases =
        <
          ({
            TargetPlatform platform,
            String banner,
            String interstitial,
            String rewarded,
          })
        >[
          (
            platform: TargetPlatform.android,
            banner: AppConfig.officialAndroidBannerTestAdUnitId,
            interstitial: AppConfig.officialAndroidInterstitialTestAdUnitId,
            rewarded: AppConfig.officialAndroidRewardedTestAdUnitId,
          ),
          (
            platform: TargetPlatform.iOS,
            banner: AppConfig.officialIosBannerTestAdUnitId,
            interstitial: AppConfig.officialIosInterstitialTestAdUnitId,
            rewarded: AppConfig.officialIosRewardedTestAdUnitId,
          ),
        ];
    for (final platformCase in platformCases) {
      test(
        'uses all official ${platformCase.platform.name} test IDs',
        () async {
          final backend = _FakeGoogleMobileAdsBackend();
          final service = GoogleMobileAdsService(
            config: AppConfig.development(adsEnabled: true),
            analytics: FakeAnalyticsService(),
            backend: backend,
            targetPlatform: platformCase.platform,
          );

          await service.initialize();
          final banner = service.createBannerHandle(placement: 'home');
          await service.preloadInterstitial();
          await service.preloadRewarded();

          expect(backend.initializationCount, 1);
          expect(backend.bannerUnitIds, <String>[platformCase.banner]);
          expect(backend.interstitialUnitIds, <String>[
            platformCase.interstitial,
          ]);
          expect(backend.rewardedUnitIds, <String>[platformCase.rewarded]);
          await banner?.close();
          await service.dispose();
        },
      );
    }

    test('uses a complete Android-only production configuration', () async {
      final backend = _FakeGoogleMobileAdsBackend();
      final service = GoogleMobileAdsService(
        config: AppConfig.production(
          adsEnabled: true,
          androidBannerAdUnitId: 'production-android-banner',
          androidInterstitialAdUnitId: 'production-android-interstitial',
          androidRewardedAdUnitId: 'production-android-rewarded',
        ),
        analytics: FakeAnalyticsService(),
        backend: backend,
        targetPlatform: TargetPlatform.android,
      );

      await service.initialize();
      final banner = service.createBannerHandle(placement: 'home');
      await service.preloadInterstitial();
      await service.preloadRewarded();

      expect(service.isEnabled, isTrue);
      expect(backend.initializationCount, 1);
      expect(backend.bannerUnitIds, <String>['production-android-banner']);
      expect(backend.interstitialUnitIds, <String>[
        'production-android-interstitial',
      ]);
      expect(backend.rewardedUnitIds, <String>['production-android-rewarded']);
      await banner?.close();
      await service.dispose();
    });

    test(
      'disables ads when current platform has no configured triplet',
      () async {
        final backend = _FakeGoogleMobileAdsBackend();
        final service = GoogleMobileAdsService(
          config: AppConfig.production(
            adsEnabled: true,
            androidBannerAdUnitId: 'production-android-banner',
            androidInterstitialAdUnitId: 'production-android-interstitial',
            androidRewardedAdUnitId: 'production-android-rewarded',
          ),
          analytics: FakeAnalyticsService(),
          backend: backend,
          targetPlatform: TargetPlatform.iOS,
        );

        await service.initialize();

        expect(service.isEnabled, isFalse);
        expect(backend.initializationCount, 0);
        expect(service.createBannerHandle(placement: 'home'), isNull);
        expect(
          await service.showInterstitial(placement: 'completion'),
          AdShowResult.disabled,
        );
        await service.dispose();
      },
    );

    test(
      'initialization propagates a backend failure to composition',
      () async {
        final failure = StateError('mobile ads initialization failed');
        final backend = _FakeGoogleMobileAdsBackend()
          ..initializationFailure = failure;
        final service = _googleService(backend: backend);

        await expectLater(service.initialize(), throwsA(same(failure)));

        expect(backend.initializationCount, 1);
        expect(service.isInterstitialReady, isFalse);
        expect(service.isRewardedReady, isFalse);
      },
    );

    test('preload replaces and disposes the prior held ad', () async {
      final first = _FakeGoogleInterstitialAd();
      final second = _FakeGoogleInterstitialAd();
      final backend = _FakeGoogleMobileAdsBackend()
        ..interstitialAds.addAll(<GoogleInterstitialAdHandle>[first, second]);
      final service = _googleService(backend: backend);

      await service.preloadInterstitial();
      await service.preloadInterstitial();

      expect(first.disposalCount, 1);
      expect(second.disposalCount, 0);
      expect(service.isInterstitialReady, isTrue);
    });

    test(
      'load failure disposes held ad, clears readiness, and never throws',
      () async {
        final held = _FakeGoogleInterstitialAd();
        final backend = _FakeGoogleMobileAdsBackend()
          ..interstitialAds.add(held);
        final service = _googleService(backend: backend);
        await service.preloadInterstitial();
        backend.interstitialLoadFailures.add(StateError('load failed'));

        await expectLater(service.preloadInterstitial(), completes);

        expect(held.disposalCount, 1);
        expect(service.isInterstitialReady, isFalse);
      },
    );

    test(
      'stale interstitial load is disposed without replacing newer ad',
      () async {
        final stale = _FakeGoogleInterstitialAd();
        final current = _FakeGoogleInterstitialAd();
        final staleLoad = Completer<GoogleInterstitialAdHandle>();
        final currentLoad = Completer<GoogleInterstitialAdHandle>();
        final backend = _FakeGoogleMobileAdsBackend()
          ..interstitialLoadResults.addAll(<Future<GoogleInterstitialAdHandle>>[
            staleLoad.future,
            currentLoad.future,
          ]);
        final service = _googleService(backend: backend);

        final stalePreload = service.preloadInterstitial();
        final currentPreload = service.preloadInterstitial();
        currentLoad.complete(current);
        await currentPreload;
        staleLoad.complete(stale);
        await stalePreload;

        expect(stale.disposalCount, 1);
        expect(current.disposalCount, 0);
        expect(service.isInterstitialReady, isTrue);
      },
    );

    test(
      'show clears readiness, logs impression, and disposes on dismissal',
      () async {
        final analytics = FakeAnalyticsService();
        final ad = _FakeGoogleInterstitialAd();
        final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
        final service = _googleService(backend: backend, analytics: analytics);
        await service.preloadInterstitial();

        final result = await service.showInterstitial(placement: 'completion');
        ad.impress();
        ad.dismiss();
        await _flushMicrotasks();

        expect(result, AdShowResult.shown);
        expect(service.isInterstitialReady, isFalse);
        expect(ad.disposalCount, 1);
        expect(analytics.events, hasLength(1));
        expect(analytics.events.single.name, AnalyticsEvents.adImpression);
        expect(analytics.events.single.parameters, <String, Object>{
          AnalyticsParameters.adFormat: AdFormat.interstitial.name,
          AnalyticsParameters.placement: 'completion',
        });
      },
    );

    test(
      'failed-to-show callback returns failure and disposes the ad',
      () async {
        final ad = _FakeGoogleInterstitialAd(failDuringShow: true);
        final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadInterstitial();

        final result = await service.showInterstitial(placement: 'completion');
        await _flushMicrotasks();

        expect(result, AdShowResult.failed);
        expect(ad.disposalCount, 1);
        expect(service.isInterstitialReady, isFalse);
      },
    );

    test(
      'delayed interstitial failed-to-show callback never returns shown',
      () async {
        final ad = _FakeGoogleInterstitialAd(failAfterShow: true);
        final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadInterstitial();

        final result = await service.showInterstitial(placement: 'completion');
        await _flushMicrotasks();

        expect(result, AdShowResult.failed);
        expect(ad.disposalCount, 1);
        expect(service.isInterstitialReady, isFalse);
      },
    );

    test(
      'interstitial callback setup failure is contained and disposes the ad',
      () async {
        final ad = _FakeGoogleInterstitialAd(
          callbackSetupFailure: StateError('callback setup failed'),
        );
        final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadInterstitial();

        await expectLater(
          service.showInterstitial(placement: 'completion'),
          completion(AdShowResult.failed),
        );

        expect(ad.disposalCount, 1);
        expect(service.isInterstitialReady, isFalse);
      },
    );

    test('thrown show failure returns failure and disposes the ad', () async {
      final ad = _FakeGoogleInterstitialAd(
        showFailure: StateError('show failed'),
      );
      final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
      final service = _googleService(backend: backend);
      await service.preloadInterstitial();

      await expectLater(
        service.showInterstitial(placement: 'completion'),
        completion(AdShowResult.failed),
      );

      expect(ad.disposalCount, 1);
    });

    test(
      'reward completion and impression are logged without blocking callback',
      () async {
        final analytics = FakeAnalyticsService();
        final ad = _FakeGoogleRewardedAd(
          reward: const AdReward(type: 'coin', amount: 2),
        );
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(ad);
        final service = _googleService(backend: backend, analytics: analytics);
        final rewards = <AdReward>[];
        await service.preloadRewarded();

        final result = await service.showRewarded(
          placement: 'bonus',
          onReward: rewards.add,
        );
        ad.impress();
        ad.dismiss();
        await _flushMicrotasks();

        expect(result, AdShowResult.shown);
        expect(rewards, const <AdReward>[AdReward(type: 'coin', amount: 2)]);
        expect(
          analytics.events.map((event) => event.name),
          containsAll(<String>[
            AnalyticsEvents.rewardedAdCompleted,
            AnalyticsEvents.adImpression,
          ]),
        );
        expect(ad.disposalCount, 1);
      },
    );

    test('rewarded preload replaces and disposes the prior held ad', () async {
      final first = _FakeGoogleRewardedAd();
      final second = _FakeGoogleRewardedAd();
      final backend = _FakeGoogleMobileAdsBackend()
        ..rewardedAds.addAll(<GoogleRewardedAdHandle>[first, second]);
      final service = _googleService(backend: backend);

      await service.preloadRewarded();
      await service.preloadRewarded();

      expect(first.disposalCount, 1);
      expect(second.disposalCount, 0);
      expect(service.isRewardedReady, isTrue);
    });

    test(
      'rewarded load failure disposes held ad and clears readiness',
      () async {
        final held = _FakeGoogleRewardedAd();
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(held);
        final service = _googleService(backend: backend);
        await service.preloadRewarded();
        backend.rewardedLoadFailures.add(StateError('load failed'));

        await expectLater(service.preloadRewarded(), completes);

        expect(held.disposalCount, 1);
        expect(service.isRewardedReady, isFalse);
      },
    );

    test(
      'stale rewarded load is disposed without replacing newer ad',
      () async {
        final stale = _FakeGoogleRewardedAd();
        final current = _FakeGoogleRewardedAd();
        final staleLoad = Completer<GoogleRewardedAdHandle>();
        final currentLoad = Completer<GoogleRewardedAdHandle>();
        final backend = _FakeGoogleMobileAdsBackend()
          ..rewardedLoadResults.addAll(<Future<GoogleRewardedAdHandle>>[
            staleLoad.future,
            currentLoad.future,
          ]);
        final service = _googleService(backend: backend);

        final stalePreload = service.preloadRewarded();
        final currentPreload = service.preloadRewarded();
        currentLoad.complete(current);
        await currentPreload;
        staleLoad.complete(stale);
        await stalePreload;

        expect(stale.disposalCount, 1);
        expect(current.disposalCount, 0);
        expect(service.isRewardedReady, isTrue);
      },
    );

    test(
      'delayed rewarded failed-to-show callback never returns shown',
      () async {
        final ad = _FakeGoogleRewardedAd(failAfterShow: true);
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadRewarded();

        final result = await service.showRewarded(
          placement: 'bonus',
          onReward: (_) {},
        );
        await _flushMicrotasks();

        expect(result, AdShowResult.failed);
        expect(ad.disposalCount, 1);
        expect(service.isRewardedReady, isFalse);
      },
    );

    test(
      'rewarded callback setup failure is contained and disposes the ad',
      () async {
        final ad = _FakeGoogleRewardedAd(
          callbackSetupFailure: StateError('callback setup failed'),
        );
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadRewarded();

        await expectLater(
          service.showRewarded(placement: 'bonus', onReward: (_) {}),
          completion(AdShowResult.failed),
        );

        expect(ad.disposalCount, 1);
        expect(service.isRewardedReady, isFalse);
      },
    );

    test('thrown rewarded show failure returns failed and disposes', () async {
      final ad = _FakeGoogleRewardedAd(showFailure: StateError('show failed'));
      final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(ad);
      final service = _googleService(backend: backend);
      await service.preloadRewarded();

      await expectLater(
        service.showRewarded(placement: 'bonus', onReward: (_) {}),
        completion(AdShowResult.failed),
      );

      expect(ad.disposalCount, 1);
      expect(service.isRewardedReady, isFalse);
    });

    test(
      'caller-closed banner is unregistered before service disposal',
      () async {
        final rawBanner = _TestBannerAdHandle();
        final backend = _FakeGoogleMobileAdsBackend()..bannerAds.add(rawBanner);
        final service = _googleService(backend: backend);
        final banner = service.createBannerHandle(placement: 'home');

        await banner?.close();
        await service.dispose();

        expect(rawBanner.closeInvocationCount, 1);
      },
    );

    test('service disposal closes all tracked banners exactly once', () async {
      final first = _TestBannerAdHandle();
      final second = _TestBannerAdHandle();
      final backend = _FakeGoogleMobileAdsBackend()
        ..bannerAds.addAll(<BannerAdHandle>[first, second]);
      final service = _googleService(backend: backend);
      service.createBannerHandle(placement: 'first');
      service.createBannerHandle(placement: 'second');

      await expectLater(service.dispose(), completes);

      expect(first.closeInvocationCount, 1);
      expect(second.closeInvocationCount, 1);
    });

    test(
      'service disposal resolves a pending presentation as failed',
      () async {
        final ad = _FakeGoogleInterstitialAd(holdPresentation: true);
        final backend = _FakeGoogleMobileAdsBackend()..interstitialAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadInterstitial();

        final result = service.showInterstitial(placement: 'completion');
        await _flushMicrotasks();
        await service.dispose();

        await expectLater(result, completion(AdShowResult.failed));
        expect(ad.disposalCount, 1);
      },
    );

    test(
      'service disposal resolves a pending rewarded presentation as failed',
      () async {
        final ad = _FakeGoogleRewardedAd(holdPresentation: true);
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.add(ad);
        final service = _googleService(backend: backend);
        await service.preloadRewarded();

        final result = service.showRewarded(
          placement: 'bonus',
          onReward: (_) {},
        );
        await _flushMicrotasks();
        await service.dispose();

        await expectLater(result, completion(AdShowResult.failed));
        expect(ad.disposalCount, 1);
      },
    );

    test(
      'reentrant interstitial disposal cannot mutate a live shutdown map',
      () async {
        final ads = <_FakeGoogleInterstitialAd>[
          _FakeGoogleInterstitialAd(dismissDuringDispose: true),
          _FakeGoogleInterstitialAd(dismissDuringDispose: true),
        ];
        final backend = _FakeGoogleMobileAdsBackend()
          ..interstitialAds.addAll(ads);
        final service = _googleService(backend: backend);
        for (final ad in ads) {
          await service.preloadInterstitial();
          expect(
            await service.showInterstitial(placement: 'completion'),
            AdShowResult.shown,
          );
          expect(ad.disposalCount, 0);
        }

        await expectLater(service.dispose(), completes);

        expect(ads.map((ad) => ad.disposalCount), everyElement(1));
      },
    );

    test(
      'reentrant rewarded disposal cannot mutate a live shutdown map',
      () async {
        final ads = <_FakeGoogleRewardedAd>[
          _FakeGoogleRewardedAd(failDuringDispose: true),
          _FakeGoogleRewardedAd(failDuringDispose: true),
        ];
        final backend = _FakeGoogleMobileAdsBackend()..rewardedAds.addAll(ads);
        final service = _googleService(backend: backend);
        for (final ad in ads) {
          await service.preloadRewarded();
          expect(
            await service.showRewarded(placement: 'bonus', onReward: (_) {}),
            AdShowResult.shown,
          );
          expect(ad.disposalCount, 0);
        }

        await expectLater(service.dispose(), completes);

        expect(ads.map((ad) => ad.disposalCount), everyElement(1));
      },
    );

    test('repeated full-screen churn disposes every handle once', () async {
      final interstitials = List<_FakeGoogleInterstitialAd>.generate(
        8,
        (_) => _FakeGoogleInterstitialAd(),
      );
      final rewarded = List<_FakeGoogleRewardedAd>.generate(
        8,
        (_) => _FakeGoogleRewardedAd(),
      );
      final backend = _FakeGoogleMobileAdsBackend()
        ..interstitialAds.addAll(interstitials)
        ..rewardedAds.addAll(rewarded);
      final service = _googleService(backend: backend);

      for (var index = 0; index < interstitials.length; index += 1) {
        await service.preloadInterstitial();
        await service.preloadRewarded();
        expect(
          await service.showInterstitial(placement: 'completion'),
          AdShowResult.shown,
        );
        expect(
          await service.showRewarded(placement: 'bonus', onReward: (_) {}),
          AdShowResult.shown,
        );
        interstitials[index].dismiss();
        rewarded[index].dismiss();
        await _flushMicrotasks();
      }

      await service.dispose();

      expect(interstitials.map((ad) => ad.disposalCount), everyElement(1));
      expect(rewarded.map((ad) => ad.disposalCount), everyElement(1));
      expect(service.isInterstitialReady, isFalse);
      expect(service.isRewardedReady, isFalse);
    });

    test('dispose releases prepared and presented ads exactly once', () async {
      final interstitial = _FakeGoogleInterstitialAd();
      final rewarded = _FakeGoogleRewardedAd();
      final backend = _FakeGoogleMobileAdsBackend()
        ..interstitialAds.add(interstitial)
        ..rewardedAds.add(rewarded);
      final service = _googleService(backend: backend);
      await service.preloadInterstitial();
      await service.preloadRewarded();
      await service.showInterstitial(placement: 'completion');

      await service.dispose();
      await service.dispose();
      interstitial.dismiss();
      await _flushMicrotasks();

      expect(service.isEnabled, isFalse);
      expect(interstitial.disposalCount, 1);
      expect(rewarded.disposalCount, 1);
    });

    test('configuration-disabled service never calls the backend', () async {
      final backend = _FakeGoogleMobileAdsBackend();
      final service = GoogleMobileAdsService(
        config: AppConfig.development(),
        analytics: FakeAnalyticsService(),
        backend: backend,
        targetPlatform: TargetPlatform.android,
      );

      await service.initialize();
      await service.preloadInterstitial();

      expect(service.isEnabled, isFalse);
      expect(backend.initializationCount, 0);
      expect(
        await service.showInterstitial(placement: 'completion'),
        AdShowResult.disabled,
      );
    });
  });
}

GoogleMobileAdsService _googleService({
  required _FakeGoogleMobileAdsBackend backend,
  FakeAnalyticsService? analytics,
}) {
  return GoogleMobileAdsService(
    config: AppConfig.development(adsEnabled: true),
    analytics: analytics ?? FakeAnalyticsService(),
    backend: backend,
    targetPlatform: TargetPlatform.android,
  );
}

Future<void> _flushMicrotasks() async {
  await Future<void>.delayed(Duration.zero);
}

final class _FakeGoogleMobileAdsBackend implements GoogleMobileAdsBackend {
  int initializationCount = 0;
  Object? initializationFailure;
  final List<String> bannerUnitIds = <String>[];
  final List<String> interstitialUnitIds = <String>[];
  final List<String> rewardedUnitIds = <String>[];
  final List<GoogleInterstitialAdHandle> interstitialAds =
      <GoogleInterstitialAdHandle>[];
  final List<GoogleRewardedAdHandle> rewardedAds = <GoogleRewardedAdHandle>[];
  final List<BannerAdHandle> bannerAds = <BannerAdHandle>[];
  final List<Future<GoogleInterstitialAdHandle>> interstitialLoadResults =
      <Future<GoogleInterstitialAdHandle>>[];
  final List<Future<GoogleRewardedAdHandle>> rewardedLoadResults =
      <Future<GoogleRewardedAdHandle>>[];
  final List<Object> interstitialLoadFailures = <Object>[];
  final List<Object> rewardedLoadFailures = <Object>[];

  @override
  Future<void> initialize() async {
    initializationCount += 1;
    final failure = initializationFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  BannerAdHandle createBanner({
    required String adUnitId,
    required VoidCallback onImpression,
  }) {
    bannerUnitIds.add(adUnitId);
    if (bannerAds.isNotEmpty) {
      return bannerAds.removeAt(0);
    }
    return _TestBannerAdHandle();
  }

  @override
  Future<GoogleInterstitialAdHandle> loadInterstitial({
    required String adUnitId,
  }) async {
    interstitialUnitIds.add(adUnitId);
    if (interstitialLoadFailures.isNotEmpty) {
      throw interstitialLoadFailures.removeAt(0);
    }
    if (interstitialLoadResults.isNotEmpty) {
      return interstitialLoadResults.removeAt(0);
    }
    if (interstitialAds.isEmpty) {
      return _FakeGoogleInterstitialAd();
    }
    return interstitialAds.removeAt(0);
  }

  @override
  Future<GoogleRewardedAdHandle> loadRewarded({
    required String adUnitId,
  }) async {
    rewardedUnitIds.add(adUnitId);
    if (rewardedLoadFailures.isNotEmpty) {
      throw rewardedLoadFailures.removeAt(0);
    }
    if (rewardedLoadResults.isNotEmpty) {
      return rewardedLoadResults.removeAt(0);
    }
    if (rewardedAds.isEmpty) {
      return _FakeGoogleRewardedAd();
    }
    return rewardedAds.removeAt(0);
  }
}

final class _FakeGoogleInterstitialAd implements GoogleInterstitialAdHandle {
  _FakeGoogleInterstitialAd({
    this.showFailure,
    this.callbackSetupFailure,
    this.failDuringShow = false,
    this.failAfterShow = false,
    this.holdPresentation = false,
    this.dismissDuringDispose = false,
  });

  final Object? showFailure;
  final Object? callbackSetupFailure;
  final bool failDuringShow;
  final bool failAfterShow;
  final bool holdPresentation;
  final bool dismissDuringDispose;
  GoogleFullScreenCallbacks? callbacks;
  int disposalCount = 0;

  @override
  void setCallbacks(GoogleFullScreenCallbacks callbacks) {
    final failure = callbackSetupFailure;
    if (failure != null) {
      throw failure;
    }
    this.callbacks = callbacks;
  }

  @override
  Future<void> show() async {
    final failure = showFailure;
    if (failure != null) {
      throw failure;
    }
    if (failDuringShow) {
      callbacks?.onFailedToShow(StateError('failed in callback'));
      return;
    }
    if (failAfterShow) {
      unawaited(
        Future<void>.delayed(Duration.zero, () {
          callbacks?.onFailedToShow(StateError('delayed callback failure'));
        }),
      );
      return;
    }
    if (holdPresentation) {
      return;
    }
    callbacks?.onShown();
  }

  void impress() => callbacks?.onImpression();

  void dismiss() => callbacks?.onDismissed();

  @override
  Future<void> dispose() {
    disposalCount += 1;
    if (dismissDuringDispose) {
      dismiss();
    }
    return Future<void>.value();
  }
}

final class _FakeGoogleRewardedAd implements GoogleRewardedAdHandle {
  _FakeGoogleRewardedAd({
    this.reward = const AdReward(type: 'fake', amount: 1),
    this.showFailure,
    this.callbackSetupFailure,
    this.failAfterShow = false,
    this.holdPresentation = false,
    this.failDuringDispose = false,
  });

  final AdReward reward;
  final Object? showFailure;
  final Object? callbackSetupFailure;
  final bool failAfterShow;
  final bool holdPresentation;
  final bool failDuringDispose;
  GoogleFullScreenCallbacks? callbacks;
  int disposalCount = 0;

  @override
  void setCallbacks(GoogleFullScreenCallbacks callbacks) {
    final failure = callbackSetupFailure;
    if (failure != null) {
      throw failure;
    }
    this.callbacks = callbacks;
  }

  @override
  Future<void> show({required RewardEarnedCallback onReward}) async {
    final failure = showFailure;
    if (failure != null) {
      throw failure;
    }
    if (failAfterShow) {
      unawaited(
        Future<void>.delayed(Duration.zero, () {
          callbacks?.onFailedToShow(StateError('delayed callback failure'));
        }),
      );
      return;
    }
    if (holdPresentation) {
      return;
    }
    callbacks?.onShown();
    onReward(reward);
  }

  void impress() => callbacks?.onImpression();

  void dismiss() => callbacks?.onDismissed();

  @override
  Future<void> dispose() {
    disposalCount += 1;
    if (failDuringDispose) {
      callbacks?.onFailedToShow(StateError('failed during disposal'));
    }
    return Future<void>.value();
  }
}

final class _TestBannerAdHandle extends ChangeNotifier
    implements BannerAdHandle {
  bool _closed = false;
  int closeInvocationCount = 0;

  @override
  double get height => 50;

  @override
  BannerAdState get value => BannerAdState.loaded;

  @override
  Widget buildAdWidget() => const SizedBox();

  @override
  Future<void> close() async {
    closeInvocationCount += 1;
    if (!_closed) {
      _closed = true;
      super.dispose();
    }
  }
}
