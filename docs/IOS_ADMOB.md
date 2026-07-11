# iOS AdMob native configuration

`ios/Runner/Info.plist` keeps both native keys required by Google Mobile Ads:
`GADApplicationIdentifier` and `SKAdNetworkItems`. The checked-in network list is
the Google and participating-buyer list published by Google, including Google's
`cstr6suwn9.skadnetwork` identifier.

Official sources:

- [Google Mobile Ads iOS quick start](https://developers.google.com/admob/ios/quick-start)
- [Google Mobile Ads iOS privacy strategies](https://developers.google.com/admob/ios/privacy/strategies)

The list was last compared with the official page on 2026-07-11 (Google page
revision: 2026-07-08). Before each App Store release, compare the plist against
the official list. If mediation is enabled, also add identifiers required by
each mediation partner. Update the Dart configuration test and the hosted
`RunnerTests` assertion whenever the native configuration changes.

Validate locally with:

```bash
plutil -lint ios/Runner/Info.plist
flutter test test/platform/native_ad_configuration_test.dart
```
