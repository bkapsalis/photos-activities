import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import 'adsense_element.dart';

/// One AdSense display ad, drawn by Google's script inside the page.
///
/// Flutter has to be told how tall it is, so the height follows the ad's own
/// once Google has picked one; see [AdSenseElement].
class AdSenseUnit extends StatefulWidget {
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
  State<AdSenseUnit> createState() => _AdSenseUnitState();
}

class _AdSenseUnitState extends State<AdSenseUnit> {
  late double _height = widget.initialHeight;
  AdSenseElement? _ad;

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  void _setHeight(double height) {
    if (mounted && height != _height) setState(() => _height = height);
  }

  void _onElementCreated(Object element) {
    final ad = _ad = AdSenseElement(
      client: widget.client,
      slot: widget.slot,
      onHeight: _setHeight,
    );
    (element as web.HTMLElement)
      ..style.width = '100%'
      ..style.height = '100%'
      ..append(ad.ins);
    ad.loadScript();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _height,
    child: HtmlElementView.fromTagName(
      tagName: 'div',
      onElementCreated: _onElementCreated,
    ),
  );
}
