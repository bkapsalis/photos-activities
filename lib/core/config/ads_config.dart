import 'package:flutter/foundation.dart';

/// One flavor's ad ids. None of them are secrets: every ad request carries
/// them.
///
/// The AdMob *app* ids are not here. Google's SDK reads those from the native
/// builds: ADMOB_APP_ID in android/app/build.gradle.kts and GAD_APP_ID in
/// ios/Flutter/{Dev,Staging,Prod}.xcconfig.
class AdsConfig {
  final String androidBannerUnitId;
  final String iosBannerUnitId;

  /// AdSense, for the website: `ca-pub-…` and the ad slot's number.
  final String adSenseClient;
  final String adSenseSlot;

  /// Show a grey box where the website's ads would be. AdSense has no test
  /// ads, and showing real ones to yourself can get an account closed.
  final bool webPlaceholder;

  /// Dev only: the phone that is treated as being in Europe, to try the
  /// consent form. Null everywhere else. See main_dev.dart.
  final String? consentTestDeviceId;

  const AdsConfig({
    required this.androidBannerUnitId,
    required this.iosBannerUnitId,
    required this.adSenseClient,
    required this.adSenseSlot,
  }) : webPlaceholder = false,
       consentTestDeviceId = null;

  /// Google's own test banners, for dev and staging. They always fill, earn
  /// nothing, and are safe to tap.
  const AdsConfig.test({this.consentTestDeviceId})
    : androidBannerUnitId = 'ca-app-pub-3940256099942544/9214589741',
      iosBannerUnitId = 'ca-app-pub-3940256099942544/2435281174',
      adSenseClient = '',
      adSenseSlot = '',
      webPlaceholder = true;

  /// No ads at all.
  const AdsConfig.none()
    : androidBannerUnitId = '',
      iosBannerUnitId = '',
      adSenseClient = '',
      adSenseSlot = '',
      webPlaceholder = false,
      consentTestDeviceId = null;

  static final _unitId = RegExp(r'^ca-app-pub-\d{16}/\d{10}$');
  static final _client = RegExp(r'^ca-pub-\d{16}$');
  static final _slot = RegExp(r'^\d+$');

  /// The banner ad unit for [platform], or null where there is none: no ads
  /// on that platform, or a placeholder nobody has filled in yet.
  String? bannerUnitIdFor(TargetPlatform platform) {
    final id = switch (platform) {
      TargetPlatform.android => androidBannerUnitId,
      TargetPlatform.iOS => iosBannerUnitId,
      _ => '',
    };
    return _unitId.hasMatch(id) ? id : null;
  }

  bool get hasAdSense =>
      _client.hasMatch(adSenseClient) && _slot.hasMatch(adSenseSlot);

  /// Whether ads could be shown here at all, before asking Remote Config.
  bool isSetFor({required bool isWeb, required TargetPlatform platform}) =>
      isWeb ? webPlaceholder || hasAdSense : bannerUnitIdFor(platform) != null;
}
