import 'package:flutter/material.dart';

import '../../config/ads_config.dart';
import '../../theme/app_colors.dart';
import 'adsense_unit_stub.dart'
    if (dart.library.js_interop) 'adsense_unit_web.dart';

/// The website's ad: an AdSense display ad, or in dev and staging a grey box
/// the same size showing where it would be.
class WebAdSlot extends StatelessWidget {
  static const height = 250.0;

  final AdsConfig config;

  const WebAdSlot({super.key, required this.config});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: config.webPlaceholder
          ? Container(
              height: height,
              alignment: Alignment.center,
              color: Colors.grey.shade300,
              child: const Text(
                'Ad',
                style: TextStyle(fontSize: 16, color: AppColors.textSecondary),
              ),
            )
          // No "Ad" label here: AdSense marks its own ads, and its rules
          // allow only "Advertisements" or "Sponsored links" beside them.
          : AdSenseUnit(
              client: config.adSenseClient,
              slot: config.adSenseSlot,
              initialHeight: height,
            ),
    );
  }
}
