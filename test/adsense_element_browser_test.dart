@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:bills_bay_area/core/widgets/ads/adsense_element.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// Web. Skipped by a plain `flutter test`; run with --platform chrome.
///
/// Google's script is never loaded: the test plays its part.
void main() {
  late List<double> heights;
  late AdSenseElement ad;
  late web.HTMLElement box;

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 100));
  int requests() => (globalContext['adsbygoogle'] as JSArray?)?.length ?? 0;

  setUp(() {
    globalContext.delete('adsbygoogle'.toJS);
    heights = [];
    ad = AdSenseElement(
      client: 'ca-pub-1234567890123456',
      slot: '42',
      onHeight: heights.add,
    );
    box = web.HTMLDivElement()..append(ad.ins);
  });
  tearDown(() {
    ad.dispose();
    box.remove();
  });

  test('carries what AdSense needs', () {
    expect(ad.ins.tagName, 'INS');
    expect(ad.ins.className, 'adsbygoogle');
    expect(ad.ins.getAttribute('data-ad-client'), 'ca-pub-1234567890123456');
    expect(ad.ins.getAttribute('data-ad-slot'), '42');
    expect(ad.ins.getAttribute('data-ad-format'), 'auto');
    expect(ad.ins.getAttribute('data-full-width-responsive'), 'true');
  });

  test('asks for non-personalized ads, with restricted data processing',
      () async {
    expect(ad.ins.getAttribute('data-restrict-data-processing'), '1');

    web.document.body!.append(box);
    await settle();
    final ads = globalContext['adsbygoogle']! as JSObject;
    expect((ads['requestNonPersonalizedAds'] as JSNumber?)?.toDartInt, 1);
  });

  test('asks for one ad, once it has a width on the page', () async {
    await settle();
    expect(requests(), 0);

    web.document.body!.append(box);
    await settle();
    expect(requests(), 1);
    expect(heights, isEmpty);

    // Turning the phone or resizing the window asks for no second ad.
    box.style.width = '320px';
    await settle();
    expect(requests(), 1);
  });

  test('reports the height of the ad Google picked', () async {
    web.document.body!.append(box);
    await settle();
    ad.ins.style.height = '320px';
    await settle();
    expect(heights.last, 320);
  });

  test('reports no height when there is no ad to show', () async {
    web.document.body!.append(box);
    await settle();
    ad.ins.setAttribute('data-ad-status', 'unfilled');
    await settle();
    expect(heights, [0]);
  });

  test('reports no height when Google refuses the slot', () async {
    globalContext['adsbygoogle'] = JSObject();
    web.document.body!.append(box);
    await settle();
    expect(heights, [0]);
  });
}
