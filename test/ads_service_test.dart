import 'package:bills_bay_area/core/config/ads_config.dart';
import 'package:bills_bay_area/core/config/ads_settings.dart';
import 'package:bills_bay_area/core/config/env_config.dart';
import 'package:bills_bay_area/core/services/ads_sdk.dart';
import 'package:bills_bay_area/core/services/ads_service.dart';
import 'package:bills_bay_area/core/widgets/ads/inline_banner_ad.dart';
import 'package:bills_bay_area/features/profile/privacy_choices_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Google's SDKs, writing down what they were asked to do.
class _FakeSdk implements AdsSdk {
  final calls = <String>[];
  bool consent = true;
  bool optionsRequired = false;
  bool formShows = true;
  bool initializeFails = false;
  String? testDeviceId;

  @override
  Future<void> requestConsentInfo({String? testDeviceId}) async {
    this.testDeviceId = testDeviceId;
    calls.add('info');
  }

  @override
  Future<void> showConsentFormIfRequired() async => calls.add('form');

  @override
  Future<bool> canRequestAds() async => consent;

  @override
  Future<bool> privacyOptionsRequired() async => optionsRequired;

  @override
  Future<bool> showPrivacyOptions() async {
    calls.add('options');
    return formShows;
  }

  @override
  Future<void> initialize() async {
    calls.add('initialize');
    if (initializeFails) throw StateError('no Google Play services');
  }
}

const _allOn = AdsSettings(
  enabledAndroid: true,
  enabledIos: true,
  enabledWeb: true,
);

EnvConfig _env({
  Environment environment = Environment.dev,
  AdsConfig ads = const AdsConfig.test(),
}) => EnvConfig(
  environment: environment,
  title: 'Test',
  firebaseProjectId: 'test',
  googleServerClientId: '1-test.apps.googleusercontent.com',
  ads: ads,
);

/// Ids not filled in yet, as main_prod.dart had before the real ones.
const _placeholders = AdsConfig(
  androidBannerUnitId: 'SET_ME_PROD_ADMOB_BANNER_UNIT_ID_ANDROID',
  iosBannerUnitId: 'SET_ME_PROD_ADMOB_BANNER_UNIT_ID_IOS',
  adSenseClient: 'SET_ME_PROD_ADSENSE_CLIENT',
  adSenseSlot: 'SET_ME_PROD_ADSENSE_SLOT',
);

void main() {
  late _FakeSdk sdk;
  setUp(() => sdk = _FakeSdk());

  AdsService service(
    AdsSettings settings, {
    TargetPlatform platform = TargetPlatform.android,
    bool isWeb = false,
  }) => AdsService(
    sdk: sdk,
    loadSettings: () async => settings,
    platform: platform,
    isWeb: isWeb,
  );

  group('Remote Config', () {
    test('has ads off everywhere until someone turns them on', () {
      expect(const AdsSettings().toDefaults(), {
        'ads_enabled_android': false,
        'ads_enabled_ios': false,
        'ads_enabled_web': false,
        'ads_grid_interval': 10,
        'ads_feed_interval': 8,
      });
    });

    test('switches each platform on its own', () {
      List<bool> on(AdsSettings s) => [
        s.enabledOn(isWeb: false, platform: TargetPlatform.android),
        s.enabledOn(isWeb: false, platform: TargetPlatform.iOS),
        // The website, on a phone's browser as on a computer.
        s.enabledOn(isWeb: true, platform: TargetPlatform.android),
        s.enabledOn(isWeb: true, platform: TargetPlatform.macOS),
      ];
      expect(on(const AdsSettings()), [false, false, false, false]);
      expect(on(const AdsSettings(enabledAndroid: true)), [
        true,
        false,
        false,
        false,
      ]);
      expect(on(const AdsSettings(enabledIos: true)), [
        false,
        true,
        false,
        false,
      ]);
      expect(on(const AdsSettings(enabledWeb: true)), [
        false,
        false,
        true,
        true,
      ]);
      expect(
        _allOn.enabledOn(isWeb: false, platform: TargetPlatform.macOS),
        isFalse,
      );
    });
  });

  group('AdsService', () {
    test('shows ads at the intervals from Remote Config', () async {
      final ads = service(
        const AdsSettings(
          enabledAndroid: true,
          gridInterval: 6,
          feedInterval: 4,
        ),
      );
      expect(ads.status.value.gridInterval, 0);
      await ads.start(_env());

      expect(ads.status.value.gridInterval, 6);
      expect(ads.status.value.feedInterval, 4);
      expect(sdk.calls, ['info', 'form', 'initialize']);
    });

    test('switched off: asks Google about consent but shows no form', () async {
      final ads = service(const AdsSettings(enabledIos: true));
      await ads.start(_env());

      expect(ads.status.value.gridInterval, 0);
      expect(ads.status.value.feedInterval, 0);
      expect(sdk.calls, ['info']);
    });

    test('without consent the ads SDK is never started', () async {
      sdk
        ..consent = false
        ..optionsRequired = true;
      final ads = service(_allOn);
      await ads.start(_env());

      expect(ads.status.value.gridInterval, 0);
      expect(ads.status.value.privacyOptionsRequired, isTrue);
      expect(sdk.calls, isNot(contains('initialize')));

      // Agreeing later, from the profile screen, brings the ads in.
      sdk.consent = true;
      expect(await ads.showPrivacyOptions(), isTrue);
      expect(ads.status.value.gridInterval, 10);
      expect(sdk.calls, ['info', 'form', 'options', 'initialize']);

      // And the SDK is started once, however often that is opened.
      await ads.showPrivacyOptions();
      expect(sdk.calls.where((c) => c == 'initialize'), hasLength(1));
    });

    test('the website shows ads without the phone SDKs', () async {
      final ads = service(_allOn, isWeb: true);
      await ads.start(_env());

      expect(ads.status.value.gridInterval, 10);
      expect(sdk.calls, isEmpty);
    });

    test('production placeholders mean no ads and no calls', () async {
      final env = _env(environment: Environment.prod, ads: _placeholders);
      for (final isWeb in [true, false]) {
        final ads = service(_allOn, isWeb: isWeb);
        await ads.start(env);
        expect(ads.status.value.gridInterval, 0);
      }
      expect(sdk.calls, isEmpty);
    });

    test('an SDK that fails to start leaves the app without ads', () async {
      sdk.initializeFails = true;
      final ads = service(_allOn);
      await ads.start(_env());
      expect(ads.status.value.gridInterval, 0);
    });

    test('only dev pretends a phone is in Europe', () async {
      const config = AdsConfig.test(consentTestDeviceId: 'ABC');
      await service(_allOn).start(_env(ads: config));
      expect(sdk.testDeviceId, 'ABC');

      await service(
        _allOn,
      ).start(_env(environment: Environment.staging, ads: config));
      expect(sdk.testDeviceId, isNull);
    });
  });

  group('AdsConfig', () {
    test('dev and staging use Google\'s test banners', () {
      const config = AdsConfig.test();
      expect(
        config.bannerUnitIdFor(TargetPlatform.android),
        'ca-app-pub-3940256099942544/9214589741',
      );
      expect(
        config.bannerUnitIdFor(TargetPlatform.iOS),
        'ca-app-pub-3940256099942544/2435281174',
      );
      expect(config.bannerUnitIdFor(TargetPlatform.macOS), isNull);
      expect(config.webPlaceholder, isTrue);
      expect(config.hasAdSense, isFalse);
    });

    test('an unfilled placeholder is not an ad unit', () {
      expect(_placeholders.bannerUnitIdFor(TargetPlatform.android), isNull);
      expect(_placeholders.bannerUnitIdFor(TargetPlatform.iOS), isNull);
      expect(_placeholders.hasAdSense, isFalse);
    });

    test('the website has no ads until client and slot are both filled in',
        () async {
      const noSlot = AdsConfig(
        androidBannerUnitId: '',
        iosBannerUnitId: '',
        adSenseClient: 'ca-pub-1234567890123456',
        adSenseSlot: 'SET_ME_PROD_ADSENSE_SLOT',
      );
      expect(noSlot.hasAdSense, isFalse);
      final ads = service(_allOn, isWeb: true);
      await ads.start(_env(ads: noSlot));
      expect(ads.status.value.gridInterval, 0);
      expect(ads.status.value.feedInterval, 0);
    });

    test('a filled-in website still waits for its Remote Config switch',
        () async {
      const filled = AdsConfig(
        androidBannerUnitId: '',
        iosBannerUnitId: '',
        adSenseClient: 'ca-pub-1234567890123456',
        adSenseSlot: '1234567890',
      );
      expect(filled.hasAdSense, isTrue);

      final off = service(
        const AdsSettings(enabledAndroid: true, enabledIos: true),
        isWeb: true,
      );
      await off.start(_env(ads: filled));
      expect(off.status.value.gridInterval, 0);
      expect(off.status.value.feedInterval, 0);

      final on = service(const AdsSettings(enabledWeb: true), isWeb: true);
      await on.start(_env(ads: filled));
      expect(on.status.value.gridInterval, 10);
    });

    test('every ad request asks for non-personalized ads only', () {
      // Restricted data processing; the privacy policy depends on it.
      expect(InlineBannerAd.adRequest.extras, {'rdp': '1'});
    });
  });

  group('Privacy choices', () {
    Future<void> pumpTile(WidgetTester tester, AdsService ads) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: PrivacyChoicesTile(service: ads)),
          ),
        );

    testWidgets('is offered only where it is required', (tester) async {
      final ads = service(_allOn);
      await pumpTile(tester, ads);
      await ads.start(_env());
      await tester.pump();
      expect(find.text('Privacy choices'), findsNothing);

      sdk.optionsRequired = true;
      await ads.start(_env());
      await tester.pump();
      expect(find.text('Privacy choices'), findsOneWidget);
    });

    testWidgets('opens the form, and says so when it cannot', (tester) async {
      sdk.optionsRequired = true;
      final ads = service(_allOn);
      await ads.start(_env());
      await pumpTile(tester, ads);

      await tester.tap(find.text('Privacy choices'));
      await tester.pump();
      expect(sdk.calls.last, 'options');
      expect(find.byType(SnackBar), findsNothing);

      sdk.formShows = false;
      await tester.tap(find.text('Privacy choices'));
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
