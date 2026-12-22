import 'package:bills_bay_area/core/utils/ad_placement.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The chunks as `10+ 10+ 5`: photos in each, a plus where an ad follows.
  String layout(int count, {required int interval, bool adAtEnd = false}) =>
      adChunks(
        count,
        interval: interval,
        adAtEnd: adAtEnd,
      ).map((c) => '${c.length}${c.adAfter ? '+' : ''}').join(' ');

  test('the grid puts an ad between runs, never at the end', () {
    expect(layout(25, interval: 10), '10+ 10+ 5');
    expect(layout(20, interval: 10), '10+ 10');
    expect(layout(11, interval: 10), '10+ 1');
  });

  test('a tab with one run or less has no ad', () {
    expect(layout(10, interval: 10), '10');
    expect(layout(3, interval: 10), '3');
    expect(layout(0, interval: 10), '');
  });

  test('Explore puts an ad after every full run, the last one too', () {
    expect(layout(16, interval: 8, adAtEnd: true), '8+ 8+');
    expect(layout(17, interval: 8, adAtEnd: true), '8+ 8+ 1');
    expect(layout(8, interval: 8, adAtEnd: true), '8+');
    expect(layout(7, interval: 8, adAtEnd: true), '7');
  });

  test('an interval below 1 means no ads', () {
    expect(layout(25, interval: 0), '25');
    expect(layout(25, interval: -3), '25');
    expect(layout(25, interval: 0, adAtEnd: true), '25');
  });

  test('every photo appears once, in order', () {
    for (var count = 0; count <= 40; count++) {
      for (var interval = 0; interval <= 12; interval++) {
        final photos = [
          for (final c in adChunks(count, interval: interval))
            for (var i = 0; i < c.length; i++) c.start + i,
        ];
        expect(photos, List.generate(count, (i) => i));
      }
    }
  });
}
