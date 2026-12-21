import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options_prod.dart';
import 'core/config/ads_config.dart';
import 'core/config/env_config.dart';
import 'core/services/ads_service.dart';
import 'core/services/crash_reporting.dart';
import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  EnvConfig.init(EnvConfig(
    environment: Environment.prod,
    title: "Bill's Bay Area Fun Activities",
    firebaseProjectId: "photos-activities-prod",
    googleServerClientId:
        "978335208017-u5bvv9gmbvlas81dmh3i0subm3havcu7.apps.googleusercontent.com",
    // Placeholders, which mean no ads. The real ids come from the AdMob and
    // AdSense consoles.
    ads: const AdsConfig(
      androidBannerUnitId: 'SET_ME_PROD_ADMOB_BANNER_UNIT_ID_ANDROID',
      iosBannerUnitId: 'SET_ME_PROD_ADMOB_BANNER_UNIT_ID_IOS',
      adSenseClient: 'SET_ME_PROD_ADSENSE_CLIENT',
      adSenseSlot: 'SET_ME_PROD_ADSENSE_SLOT',
    ),
  ));

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    // Firebase already initialized (e.g. during hot restart)
  }

  await CrashReporting.install();

  runApp(const BillsBayAreaApp());

  unawaited(AdsService.instance.start(EnvConfig.instance));
}
