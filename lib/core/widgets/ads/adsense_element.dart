import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

const _script =
    'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js';

/// The page element Google draws one AdSense ad into, as AdSense's own
/// snippet has it, and what it takes to get it filled. Web only.
class AdSenseElement {
  /// The `<ins class="adsbygoogle">` to put on the page.
  final web.HTMLElement ins;

  /// Told how tall the ad is once Google has picked one, and 0 if there is no
  /// ad to show or Google's script is blocked.
  final void Function(double height) onHeight;

  late final web.ResizeObserver _resized;
  late final web.MutationObserver _answered;
  bool _requested = false;

  AdSenseElement({
    required String client,
    required String slot,
    required this.onHeight,
  }) : ins = web.document.createElement('ins') as web.HTMLElement {
    ins
      ..className = 'adsbygoogle'
      ..setAttribute('data-ad-client', client)
      ..setAttribute('data-ad-slot', slot)
      ..setAttribute('data-ad-format', 'auto')
      ..setAttribute('data-full-width-responsive', 'true')
      // Restricted data processing, as web/privacy.html promises.
      ..setAttribute('data-restrict-data-processing', '1');
    ins.style.display = 'block';

    _resized = web.ResizeObserver(((JSAny _, JSAny _) => _onResize()).toJS)
      ..observe(ins);
    _answered = web.MutationObserver(((JSAny _, JSAny _) => _onAnswer()).toJS)
      ..observe(
        ins,
        web.MutationObserverInit(
          attributes: true,
          attributeFilter: ['data-ad-status'.toJS].toJS,
        ),
      );
  }

  void dispose() {
    _resized.disconnect();
    _answered.disconnect();
  }

  void _onResize() {
    // AdSense refuses a slot with no width, and it has none until Flutter has
    // put it on the page.
    if (!_requested && ins.offsetWidth > 0) {
      _requested = true;
      _request();
    }
    if (ins.offsetHeight > 0) onHeight(ins.offsetHeight.toDouble());
  }

  void _onAnswer() {
    if (ins.getAttribute('data-ad-status') == 'unfilled') onHeight(0);
  }

  /// The page's `(adsbygoogle = window.adsbygoogle || []).push({})`: fill the
  /// next empty slot. Until Google's script has loaded, requests wait in a
  /// plain list. Always for a non-personalized ad, as web/privacy.html
  /// promises; Google wants that said before the push.
  void _request() {
    try {
      if (!globalContext.has('adsbygoogle')) {
        globalContext['adsbygoogle'] = JSArray();
      }
      final ads = globalContext['adsbygoogle']! as JSObject;
      ads['requestNonPersonalizedAds'] = 1.toJS;
      ads.callMethod('push'.toJS, JSObject());
    } catch (e) {
      debugPrint('[ads] AdSense refused the slot: $e');
      onHeight(0);
    }
  }

  /// Adds Google's script to the page the first time an ad is wanted, so a
  /// visit with ads off never loads it.
  void loadScript() {
    final src = '$_script?client=${ins.getAttribute('data-ad-client')}';
    var tag = web.document.querySelector('script[src="$src"]');
    if (tag == null) {
      tag = web.HTMLScriptElement()
        ..src = src
        ..async = true
        ..crossOrigin = 'anonymous';
      web.document.head!.append(tag);
    }
    // An ad blocker, usually.
    tag.addEventListener('error', ((web.Event _) => onHeight(0)).toJS);
  }
}
