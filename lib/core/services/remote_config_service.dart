import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

import '../config/ads_settings.dart';
import '../config/env_config.dart';

/// Reads Firebase Remote Config: switches changed in the Firebase console
/// that reach the app the next time it starts. Free at any volume, unlike a
/// Firestore document, which is a billed read per launch.
///
/// Failing to reach it must never get in the way of the app: the last values
/// fetched are used, or the defaults in the code.
class RemoteConfigService {
  RemoteConfigService._();

  static Future<AdsSettings> loadAds() async {
    const defaults = AdsSettings();
    try {
      final config = FirebaseRemoteConfig.instance;
      await config.setDefaults(defaults.toDefaults());
      await config.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          // How long fetched values are kept before asking again. In dev a
          // change in the console shows at the next start.
          minimumFetchInterval: EnvConfig.instance.isDev
              ? Duration.zero
              : const Duration(hours: 1),
        ),
      );
      try {
        await config.fetchAndActivate();
      } catch (e) {
        debugPrint('[remote config] could not fetch, using last values: $e');
      }
      return AdsSettings(
        enabledAndroid: config.getBool(AdsSettings.enabledAndroidKey),
        enabledIos: config.getBool(AdsSettings.enabledIosKey),
        enabledWeb: config.getBool(AdsSettings.enabledWebKey),
        gridInterval: config.getInt(AdsSettings.gridIntervalKey),
        feedInterval: config.getInt(AdsSettings.feedIntervalKey),
      );
    } catch (e) {
      debugPrint('[remote config] not available, using defaults: $e');
      return defaults;
    }
  }
}
