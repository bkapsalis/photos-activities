import 'package:bills_bay_area/core/config/ads_config.dart';
import 'package:bills_bay_area/core/services/ads_service.dart';
import 'package:bills_bay_area/core/widgets/ads/masonry_with_ads.dart';
import 'package:bills_bay_area/core/widgets/ads/web_ad_slot.dart';
import 'package:bills_bay_area/features/home/widgets/photo_masonry_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/test_photos.dart';

void main() {
  late ScrollController controller;
  late Set<int> built;
  late int adsBuilt;

  setUp(() {
    controller = ScrollController();
    built = {};
    adsBuilt = 0;
  });
  tearDown(() => controller.dispose());

  Widget ad(double height) => Builder(
    builder: (_) {
      adsBuilt++;
      return SizedBox(
        key: UniqueKey(),
        height: height,
        child: const Text('Ad'),
      );
    },
  );

  Widget grid({
    int count = 60,
    int interval = 10,
    double adHeight = 200,
    bool adAtEnd = false,
  }) => MaterialApp(
    home: Scaffold(
      body: MasonryWithAds(
        controller: controller,
        physics: const ClampingScrollPhysics(),
        crossAxisCount: 2,
        spacing: 12,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: count,
        itemBuilder: (_, i) {
          built.add(i);
          return SizedBox(
            key: ValueKey('photo $i'),
            height: 150,
            child: Text('photo $i'),
          );
        },
        adInterval: interval,
        adAtEnd: adAtEnd,
        adBuilder: (_) => ad(adHeight),
      ),
    ),
  );

  Rect rectOf(WidgetTester tester, String key) =>
      tester.getRect(find.byKey(ValueKey(key)));

  testWidgets('the ad spans the grid, between photo 10 and photo 11', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(grid());

    final adRect = tester.getRect(find.text('Ad').first);
    expect(adRect.left, 16);
    expect(adRect.width, 400 - 32);
    expect(rectOf(tester, 'photo 9').bottom, lessThan(adRect.top));
    expect(rectOf(tester, 'photo 10').top, greaterThanOrEqualTo(adRect.bottom));
    // Five rows of 150 with a gap of 12 after each, then the ad.
    expect(rectOf(tester, 'photo 10').top, 5 * 162 + 200);
    expect(rectOf(tester, 'photo 10').left, 16);
  });

  testWidgets('an ad that takes no room leaves only the grid\'s own gap', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(grid(adHeight: 0));
    expect(
      rectOf(tester, 'photo 10').top - rectOf(tester, 'photo 8').bottom,
      12,
    );
  });

  testWidgets('ads and photos far down wait until they are scrolled to', (
    tester,
  ) async {
    // 600 tall, and 250 more kept ready, which the first ad is just within.
    await tester.pumpWidget(grid());
    expect(adsBuilt, 1);
    expect(built, {for (var i = 0; i < 10; i++) i});

    controller.jumpTo(1000);
    await tester.pump();
    expect(adsBuilt, 2);
    expect(built, isNot(contains(30)));
  });

  testWidgets('photos scrolled well past are let go, ads are not', (
    tester,
  ) async {
    await tester.pumpWidget(grid());
    controller.jumpTo(2500);
    await tester.pump();
    controller.jumpTo(2501);
    await tester.pump();
    expect(find.text('photo 0', skipOffstage: false), findsNothing);
    final kept = adsBuilt;

    controller.jumpTo(0);
    await tester.pump();
    expect(rectOf(tester, 'photo 0').top, 0);
    expect(adsBuilt, kept);
  });

  // SliverMasonryGrid, one after another, sends the reader back up.
  testWidgets('scrolling down and back up never jumps', (tester) async {
    await tester.pumpWidget(grid());
    final last = find.text('photo 59');
    var steps = 0;
    while (last.evaluate().isEmpty && steps++ < 200) {
      final to = controller.offset + 90;
      controller.jumpTo(to);
      await tester.pump();
      expect(controller.offset, to);
    }
    expect(last, findsOneWidget);
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(built, {for (var i = 0; i < 60; i++) i});
    expect(adsBuilt, 5);
    expect(rectOf(tester, 'photo 59').bottom, 600 - 24);

    // On the way up a photo moves only as far as the finger does.
    while (controller.offset > 90) {
      final photo = find.textContaining('photo').hitTestable().first;
      final id = tester.widget<Text>(photo).data!;
      final before = rectOf(tester, id).top;
      controller.jumpTo(controller.offset - 90);
      await tester.pump();
      if (find.byKey(ValueKey(id)).evaluate().isEmpty) continue;
      expect(rectOf(tester, id).top, closeTo(before + 90, 0.01));
    }
  });

  testWidgets('with ads off it is one plain grid', (tester) async {
    await tester.pumpWidget(grid(interval: 0));
    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pump();
    expect(adsBuilt, 0);
    expect(find.text('photo 59'), findsOneWidget);
  });

  testWidgets('returning to a photo works past several ads', (tester) async {
    AdsService.instance.status.value = const AdsStatus(gridInterval: 10);
    addTearDown(() => AdsService.instance.status.value = const AdsStatus());
    var done = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PhotoMasonryGrid(
            photos: testPhotos(60),
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            crossAxisCount: 2,
            spacing: 12,
            padding: const EdgeInsets.all(16),
            focusPhotoId: 'p52',
            onFocusDone: () => done++,
            tileBuilder: (photo, _) => SizedBox(
              key: ValueKey('tile-${photo.id}'),
              height: 150.0 + (photo.id.hashCode % 5) * 30,
            ),
            adBuilder: (_) => ad(250),
          ),
        ),
      ),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final tile = tester.getRect(find.byKey(const ValueKey('tile-p52')));
    expect(tile.top, greaterThanOrEqualTo(0));
    expect(tile.bottom, lessThanOrEqualTo(600));
    expect(done, 1);
  });

  testWidgets('dev\'s website shows a grey box in place of an ad', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: WebAdSlot(config: AdsConfig.test())),
      ),
    );
    expect(find.text('Ad'), findsOneWidget);
    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(WebAdSlot),
              matching: find.byType(Container),
            ),
          )
          .height,
      250,
    );
  });
}
