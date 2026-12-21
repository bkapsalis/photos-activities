import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Google's ads and consent SDKs, behind the few calls [AdsService] makes, so
/// tests can stand in for them.
///
/// Android and iOS only. The package compiles for the web but does not work
/// there, so on web every call here does nothing.
class AdsSdk {
  const AdsSdk();

  /// Asks Google whether this person must be asked for consent. Needed on
  /// every launch: until it has run, [canRequestAds] says no.
  ///
  /// Never throws. When Google cannot be reached, [canRequestAds] goes by
  /// what was answered last time.
  ///
  /// With [testDeviceId], that phone counts as being in Europe, where consent
  /// is required; so does any emulator or simulator, which needs no id.
  Future<void> requestConsentInfo({String? testDeviceId}) {
    if (kIsWeb) return Future.value();
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(
        consentDebugSettings: testDeviceId == null
            ? null
            : ConsentDebugSettings(
                debugGeography: DebugGeography.debugGeographyEea,
                testIdentifiers: [if (testDeviceId.isNotEmpty) testDeviceId],
              ),
      ),
      done.complete,
      (error) {
        debugPrint('[ads] consent info: ${error.errorCode} ${error.message}');
        done.complete();
      },
    );
    return done.future;
  }

  /// Shows the consent form if it is still owed, and waits for the answer.
  Future<void> showConsentFormIfRequired() async {
    if (kIsWeb) return;
    final done = Completer<void>();
    await ConsentForm.loadAndShowConsentFormIfRequired((error) {
      if (error != null) {
        debugPrint('[ads] consent form: ${error.errorCode} ${error.message}');
      }
      done.complete();
    });
    return done.future;
  }

  Future<bool> canRequestAds() async =>
      !kIsWeb && await ConsentInformation.instance.canRequestAds();

  /// Whether the law where this person is says they must be able to change
  /// their answer later.
  Future<bool> privacyOptionsRequired() async =>
      !kIsWeb &&
      await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;

  /// Opens the form to change that answer. False if it could not be shown.
  Future<bool> showPrivacyOptions() async {
    if (kIsWeb) return false;
    final done = Completer<bool>();
    await ConsentForm.showPrivacyOptionsForm((error) {
      if (error != null) {
        debugPrint('[ads] privacy form: ${error.errorCode} ${error.message}');
      }
      done.complete(error == null);
    });
    return done.future;
  }

  Future<void> initialize() async {
    if (kIsWeb) return;
    await MobileAds.instance.initialize();
  }
}
