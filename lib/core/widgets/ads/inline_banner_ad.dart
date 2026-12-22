import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../theme/app_colors.dart';

/// An AdMob banner that scrolls with the photos, as tall as the ad Google
/// picks for [width]. Android and iOS only.
///
/// Takes no room until an ad has loaded, and none if it fails to.
class InlineBannerAd extends StatefulWidget {
  final String adUnitId;

  /// The width there is for the ad, in logical pixels.
  final int width;

  const InlineBannerAd({
    super.key,
    required this.adUnitId,
    required this.width,
  });

  /// Every ad request asks for Google's restricted data processing: only
  /// non-personalized ads, chosen without what Google knows about the person,
  /// with Google as a service provider. That keeps true the privacy policy's
  /// promise that personal information is not sold or shared for advertising
  /// (US state laws such as California's).
  @visibleForTesting
  static const adRequest = AdRequest(extras: {'rdp': '1'});

  @override
  State<InlineBannerAd> createState() => _InlineBannerAdState();
}

class _InlineBannerAdState extends State<InlineBannerAd> {
  BannerAd? _ad;

  /// The loaded ad's size. Null while loading, and after a failure.
  AdSize? _size;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(InlineBannerAd old) {
    super.didUpdateWidget(old);
    // The phone was turned: an ad is made for one width.
    if (widget.width != old.width || widget.adUnitId != old.adUnitId) {
      _discard();
      _load();
    }
  }

  @override
  void dispose() {
    _discard();
    super.dispose();
  }

  void _discard() {
    _ad?.dispose();
    _ad = null;
    _size = null;
  }

  void _load() {
    if (widget.width <= 0) return;
    _ad = BannerAd(
      adUnitId: widget.adUnitId,
      size: AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(
        widget.width,
      ),
      request: InlineBannerAd.adRequest,
      listener: BannerAdListener(
        onAdLoaded: _onLoaded,
        onAdFailedToLoad: _onFailed,
      ),
    )..load();
  }

  /// Also called when Google swaps in a new ad, which may be another height.
  Future<void> _onLoaded(Ad ad) async {
    final size = await (ad as BannerAd).getPlatformAdSize();
    if (!mounted || !identical(ad, _ad)) return;
    setState(() => _size = size);
  }

  void _onFailed(Ad ad, LoadAdError error) {
    debugPrint('[ads] banner did not load: ${error.code} ${error.message}');
    // A failed swap leaves the ad before it on screen; keep that one.
    if (!identical(ad, _ad) || _size != null) return;
    _discard();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    final size = _size;
    if (ad == null || size == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text(
              'Ad',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ),
          Center(
            child: SizedBox(
              width: size.width.toDouble(),
              height: size.height.toDouble(),
              child: AdWidget(ad: ad),
            ),
          ),
        ],
      ),
    );
  }
}
