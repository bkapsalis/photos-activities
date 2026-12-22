import 'package:flutter/widgets.dart';

/// AdSense is for websites; see adsense_unit_web.dart. Phones show AdMob
/// instead, so this is never built.
class AdSenseUnit extends StatelessWidget {
  final String client;
  final String slot;
  final double initialHeight;

  const AdSenseUnit({
    super.key,
    required this.client,
    required this.slot,
    required this.initialHeight,
  });

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
