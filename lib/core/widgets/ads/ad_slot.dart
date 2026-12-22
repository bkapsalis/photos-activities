import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../config/env_config.dart';
import 'inline_banner_ad.dart';
import 'web_ad_slot.dart';

/// One full-width ad: AdMob in the phone apps, AdSense on the website.
///
/// Only for where AdsService says ads are on.
class AdSlot extends StatelessWidget {
  const AdSlot({super.key});

  @override
  Widget build(BuildContext context) {
    final ads = EnvConfig.instance.ads;
    if (kIsWeb) return WebAdSlot(config: ads);
    final unitId = ads.bannerUnitIdFor(defaultTargetPlatform);
    if (unitId == null) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) => InlineBannerAd(
        adUnitId: unitId,
        width: constraints.maxWidth.truncate(),
      ),
    );
  }
}
