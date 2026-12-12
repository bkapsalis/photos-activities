import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/features/safety/blocked_photos_notice.dart';

PhotoPost _photo(String category, String location) => PhotoPost(
  id: '$category/$location',
  imageUrl: 'https://example.test/p.jpg',
  location: Location(
    id: location.toLowerCase(),
    name: location,
    postCount: 0,
    category: category,
  ),
  user: const UserProfile(
    id: 'blocked-uid',
    name: 'Bill',
    initials: 'B',
    avatarColor: Colors.blue,
  ),
  heartCount: 0,
  category: category,
);

const _hidden = 'Photos are hidden because you blocked someone';

Future<void> _show(
  WidgetTester tester, {
  String? category,
  String? location,
  required List<PhotoPost> fromBlocked,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: BlockedPhotosNotice(
        category: category,
        location: location,
        otherwise: const Text('No photos yet'),
        photosFromBlocked: () => Stream.value(fromBlocked),
      ),
    ),
  ),
);

void main() {
  final heron = _photo('Hiking Areas', 'Vasona Lake');

  testWidgets('says why when a blocked person has photos here', (tester) async {
    await _show(tester, category: 'Hiking Areas', fromBlocked: [heron]);
    await tester.pump();
    expect(find.text(_hidden), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Unblock'), findsOneWidget);
    expect(find.text('No photos yet'), findsNothing);
  });

  testWidgets('matches the category and tab as the feed does', (tester) async {
    await _show(
      tester,
      category: ' hiking areas',
      location: 'vasona lake ',
      fromBlocked: [heron],
    );
    await tester.pump();
    expect(find.text(_hidden), findsOneWidget);
  });

  testWidgets('keeps the plain message where nothing is hidden', (
    tester,
  ) async {
    // Hidden photos elsewhere are not the reason this feed is empty.
    await _show(
      tester,
      category: 'Museums - Historic Sites',
      fromBlocked: [heron],
    );
    await tester.pump();
    expect(find.text('No photos yet'), findsOneWidget);
    expect(find.text(_hidden), findsNothing);

    await _show(
      tester,
      category: 'Hiking Areas',
      location: 'Almaden Lake',
      fromBlocked: [heron],
    );
    await tester.pump();
    expect(find.text('No photos yet'), findsOneWidget);

    await _show(tester, category: 'Hiking Areas', fromBlocked: const []);
    await tester.pump();
    expect(find.text('No photos yet'), findsOneWidget);
  });

  testWidgets('everywhere at once, for Explore', (tester) async {
    await _show(tester, fromBlocked: [heron]);
    await tester.pump();
    expect(find.text(_hidden), findsOneWidget);
  });
}
