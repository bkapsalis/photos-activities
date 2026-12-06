import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bills_bay_area/core/widgets/shared_widgets.dart';

const _long = 'Filoli Historic House and Garden';

/// A pill in a space as wide as [width], the way a photo card gives it the
/// room left of its ⋮ button.
Widget _pill(String name, {double width = 150, bool reduceMotion = false}) =>
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: Align(
                alignment: Alignment.centerLeft,
                child: LocationPill(locationName: name),
              ),
            ),
          ),
        ),
      ),
    );

double _textLeft(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name).first).dx;

void main() {
  testWidgets('a short name sits still and the pill hugs it', (tester) async {
    await tester.pumpWidget(_pill('Vasona'));

    expect(find.text('Vasona'), findsOneWidget);
    final before = _textLeft(tester, 'Vasona');
    await tester.pump(const Duration(seconds: 5));
    expect(_textLeft(tester, 'Vasona'), before);
    expect(tester.getSize(find.byType(LocationPill)).width, lessThan(150));
  });

  testWidgets('a long name stays inside its space and scrolls round', (
    tester,
  ) async {
    await tester.pumpWidget(_pill(_long));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(LocationPill)).width, 150);
    final start = _textLeft(tester, _long);

    // Rests at the start first, so the beginning can be read.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(_textLeft(tester, _long), start);

    // Then slides left.
    await tester.pump(const Duration(seconds: 2));
    expect(_textLeft(tester, _long), lessThan(start));

    // And comes round to the start again: one loop is the 2 s rest plus the
    // name and its gap at 30 points a second.
    final lap = tester.getSize(find.text(_long).first).width + 24;
    final loop = 2000 + (lap / 30 * 1000).round();
    await tester.pump(Duration(milliseconds: loop - 3500 + 500));
    expect(_textLeft(tester, _long), start);
  });

  testWidgets('a screen reader hears a scrolling name once', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_pill(_long));

    expect(find.text(_long), findsNWidgets(2));
    expect(find.bySemanticsLabel(_long), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('with animations removed a long name stays still with "…"', (
    tester,
  ) async {
    await tester.pumpWidget(_pill(_long, reduceMotion: true));

    expect(find.text(_long), findsOneWidget);
    final text = tester.widget<Text>(find.text(_long));
    expect(text.overflow, TextOverflow.ellipsis);
    final before = _textLeft(tester, _long);
    await tester.pump(const Duration(seconds: 5));
    expect(_textLeft(tester, _long), before);
  });
}
