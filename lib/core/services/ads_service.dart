import 'package:flutter/foundation.dart';

import '../config/ads_settings.dart';
import '../config/env_config.dart';
import 'ads_sdk.dart';
import 'crash_reporting.dart';
import 'remote_config_service.dart';

/// What the screens need to know about ads.
@immutable
class AdsStatus {
  /// Photos between ads, in the grids and in Explore. 0 while ads are off.
  final int gridInterval;
  final int feedInterval;

  /// Whether to offer "Privacy choices", to change the consent answer.
  final bool privacyOptionsRequired;

  const AdsStatus({
    this.gridInterval = 0,
    this.feedInterval = 0,
    this.privacyOptionsRequired = false,
  });
}

/// Decides whether this launch shows ads: the flavor must have ad ids, Remote
/// Config must have ads switched on for the platform, and on a phone Google's
/// consent rules must allow it.
///
/// Screens listen to [status], which says "no ads" until all of that has been
/// settled, and for good if any of it fails.
class AdsService {
  static final instance = AdsService();

  final AdsSdk _sdk;
  final Future<AdsSettings> Function() _loadSettings;
  final bool _isWeb;
  final TargetPlatform? _platform;

  /// The parameters are for tests.
  AdsService({
    AdsSdk sdk = const AdsSdk(),
    Future<AdsSettings> Function() loadSettings = RemoteConfigService.loadAds,
    bool isWeb = kIsWeb,
    TargetPlatform? platform,
  }) : _sdk = sdk,
       _loadSettings = loadSettings,
       _isWeb = isWeb,
       _platform = platform;

  final status = ValueNotifier<AdsStatus>(const AdsStatus());

  AdsSettings _settings = const AdsSettings();
  Future<void>? _initialized;

  TargetPlatform get _onPlatform => _platform ?? defaultTargetPlatform;

  bool get _enabled =>
      _settings.enabledOn(isWeb: _isWeb, platform: _onPlatform);

  /// Call once at startup, after Firebase.initializeApp and runApp: the
  /// consent form needs a screen to appear on. Never throws.
  Future<void> start(EnvConfig env) async {
    if (!env.ads.isSetFor(isWeb: _isWeb, platform: _onPlatform)) {
      debugPrint('[ads] no ad ids for ${env.environment.name}; ads are off');
      return;
    }
    try {
      final settings = _loadSettings();
      // Asked on every launch, ads on or off, as Google requires.
      if (!_isWeb) {
        await _sdk.requestConsentInfo(
          testDeviceId: env.isDev ? env.ads.consentTestDeviceId : null,
        );
      }
      _settings = await settings;
      // Nobody is asked to agree to ads that are switched off.
      if (_enabled && !_isWeb) await _sdk.showConsentFormIfRequired();
      await _publish();
    } catch (e, stack) {
      CrashReporting.recordError(e, stack, reason: 'starting ads');
    }
  }

  /// Opens Google's form to change the consent answer. False if it could not
  /// be shown.
  Future<bool> showPrivacyOptions() async {
    try {
      final shown = await _sdk.showPrivacyOptions();
      await _publish();
      return shown;
    } catch (e, stack) {
      CrashReporting.recordError(e, stack, reason: 'opening privacy choices');
      return false;
    }
  }

  Future<void> _publish() async {
    final show = _enabled && (_isWeb || await _sdk.canRequestAds());
    if (show && !_isWeb) await (_initialized ??= _sdk.initialize());
    status.value = AdsStatus(
      gridInterval: show ? _settings.gridInterval : 0,
      feedInterval: show ? _settings.feedInterval : 0,
      privacyOptionsRequired: !_isWeb && await _sdk.privacyOptionsRequired(),
    );
  }
}
