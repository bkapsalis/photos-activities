import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/core/widgets/app_network_image.dart';
import 'package:bills_bay_area/features/location_chat/top_photos.dart';

PhotoPost _photo(String id, String location, int hearts) => PhotoPost(
  id: id,
  imageUrl: 'https://example.test/$id.jpg',
  location: Location(
    id: location.toLowerCase(),
    name: location,
    postCount: 0,
    category: 'Hiking Areas',
  ),
  user: const UserProfile(
    id: 'u1',
    name: 'Tester',
    initials: 'T',
    avatarColor: Colors.blue,
  ),
  heartCount: hearts,
  commentCount: 0,
  aspectRatio: 1,
  category: 'Hiking Areas',
);

Future<void> _show(
  WidgetTester tester,
  String location,
  List<PhotoPost> photos,
) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: LocationTopPhotos(
        locationName: location,
        photos: () => Stream.value(photos),
      ),
    ),
  ),
);

/// The photos shown, left to right.
List<String> _shown(WidgetTester tester) => tester
    .widgetList<AppNetworkImage>(find.byType(AppNetworkImage))
    .map((image) => image.url.split('/').last.replaceAll('.jpg', ''))
    .toList();

void main() {
  final photos = [
    _photo('v1', 'Vasona Lake', 1),
    _photo('v2', 'Vasona Lake', 9),
    _photo('v3', 'Vasona Lake', 0),
    _photo('v4', 'Vasona Lake', 4),
    _photo('r1', 'Rancho', 30),
  ];

  testWidgets('shows the three best-liked photos at the place', (tester) async {
    await _show(tester, 'Vasona Lake', photos);
    await tester.pump();

    expect(find.text('Most liked photos'), findsOneWidget);
    expect(_shown(tester), ['v2', 'v4', 'v1']);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('one photo keeps the size it has among three', (tester) async {
    await _show(tester, 'Vasona Lake', photos);
    await tester.pump();
    final three = tester.getSize(find.byType(AppNetworkImage).first);

    await _show(tester, 'Rancho', photos);
    await tester.pump();

    expect(_shown(tester), ['r1']);
    expect(tester.getSize(find.byType(AppNetworkImage)), three);
  });

  testWidgets('fills the browser panel up to its width', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    // As the browser chat lays out its photo panel.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: LocationTopPhotos(
                  locationName: 'Vasona Lake',
                  large: true,
                  photos: () => Stream.value(photos),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Three squares and two 12px gaps across 720.
    expect(
      tester.getSize(find.byType(AppNetworkImage).first),
      const Size(232, 232),
    );
  });

  testWidgets('shows nothing when the reader can see no photo there', (
    tester,
  ) async {
    await _show(tester, 'Filoli', photos);
    await tester.pump();

    expect(find.text('Most liked photos'), findsNothing);
    expect(find.byType(AppNetworkImage), findsNothing);
  });
}
