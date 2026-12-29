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
    // The banner ad units "Inline banner Android" and "Inline banner iOS"
    // from the AdMob console. Ads still show only once Remote Config switches
    // them on. The AdSense client is the same publisher as AdMob, and matches
    // the site tag in web/index.html. The slot is still a placeholder, which
    // means no ads on the web.
    ads: const AdsConfig(
      androidBannerUnitId: 'ca-app-pub-8333145066927720/6921229895',
      iosBannerUnitId: 'ca-app-pub-8333145066927720/1106630585',
      adSenseClient: 'ca-pub-8333145066927720',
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
