import 'package:flutter/foundation.dart';

/// The ad switches kept in Firebase Remote Config, changed in the Firebase
/// console rather than by an app release. Off everywhere until someone turns
/// them on.
@immutable
class AdsSettings {
  static const enabledAndroidKey = 'ads_enabled_android';
  static const enabledIosKey = 'ads_enabled_ios';
  static const enabledWebKey = 'ads_enabled_web';
  static const gridIntervalKey = 'ads_grid_interval';
  static const feedIntervalKey = 'ads_feed_interval';

  final bool enabledAndroid;
  final bool enabledIos;
  final bool enabledWeb;

  /// Photos between ads in a category's or location's grid.
  final int gridInterval;

  /// Photos between ads in Explore.
  final int feedInterval;

  /// The defaults are what the app uses until Remote Config answers, and
  /// for any key missing from the console.
  const AdsSettings({
    this.enabledAndroid = false,
    this.enabledIos = false,
    this.enabledWeb = false,
    this.gridInterval = 10,
    this.feedInterval = 8,
  });

  /// In the shape Remote Config takes its in-app defaults.
  Map<String, Object> toDefaults() => {
    enabledAndroidKey: enabledAndroid,
    enabledIosKey: enabledIos,
    enabledWebKey: enabledWeb,
    gridIntervalKey: gridInterval,
    feedIntervalKey: feedInterval,
  };

  bool enabledOn({required bool isWeb, required TargetPlatform platform}) {
    if (isWeb) return enabledWeb;
    return switch (platform) {
      TargetPlatform.android => enabledAndroid,
      TargetPlatform.iOS => enabledIos,
      _ => false,
    };
  }
}
