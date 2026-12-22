import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options_dev.dart';
import 'core/config/ads_config.dart';
import 'core/config/env_config.dart';
import 'core/services/ads_service.dart';
import 'core/services/crash_reporting.dart';
import 'app.dart';

/// The phone to treat as being in Europe, to try the consent form on it. Run
/// the dev app once and copy the id from the log: on Android, the line with
/// `addTestDeviceHashedId("...")`; on iOS, `testDeviceIdentifiers = @[...]`.
/// Emulators and simulators are treated that way with this left empty.
const _consentTestDeviceId = '';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EnvConfig.init(EnvConfig(
    environment: Environment.dev,
    title: "Bill's Bay Area Fun Activities (Dev)",
    firebaseProjectId: "photos-activities-dev",
    googleServerClientId:
        "1036671893175-u1tqrdfs780uq10c9dnjk3dqtmnrjaqg.apps.googleusercontent.com",
    googlePickerApiKey: "AIzaSyAu9OaxAOcuxup7HCUksxFKys9LHKQaaGE",
    ads: const AdsConfig.test(consentTestDeviceId: _consentTestDeviceId),
  ));

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase already initialized (e.g. during hot restart)
    // Just use the existing instance.
  }

  await CrashReporting.install();

  runApp(const BillsBayAreaApp());

  unawaited(AdsService.instance.start(EnvConfig.instance));
}
