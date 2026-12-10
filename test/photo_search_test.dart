import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/core/utils/photo_search.dart';
import 'package:bills_bay_area/features/home/widgets/search_elsewhere.dart';

const _hiking = 0;
const _museums = 1;

PhotoPost _photo(
  String id,
  String locationName, {
  String category = 'Hiking Areas',
  String? region,
}) => PhotoPost(
  id: id,
  imageUrl: 'https://example.com/$id.jpg',
  location: Location(
    id: locationName.toLowerCase(),
    name: locationName,
    region: region,
    postCount: 0,
    category: category,
  ),
  user: const UserProfile(
    id: 'u1',
    name: 'Bill',
    initials: 'BK',
    avatarColor: Color(0xFF4CAF50),
  ),
  heartCount: 0,
  category: category,
);

final _photos = [
  _photo('v1', 'Vasona Lake', region: 'Los Gatos'),
  _photo('r1', 'Rancho San Antonio', region: 'Cupertino'),
  _photo('r2', 'Rancho San Antonio', region: 'Cupertino'),
  _photo(
    'f1',
    'Filoli Historic House and Garden',
    category: 'Museums - Historic Sites',
  ),
  _photo(
    'f2',
    'Filoli Historic House and Garden',
    category: 'Museums - Historic Sites',
  ),
  _photo(
    'w1',
    'Winchester Mystery House',
    category: ' museums - historic sites ',
  ),
];

void main() {
  group('matchesSearch', () {
    test('finds the place by name or region', () {
      expect(matchesSearch(_photos[0], 'vasona'), isTrue);
      expect(matchesSearch(_photos[0], 'los gatos'), isTrue);
      expect(matchesSearch(_photos[0], 'filoli'), isFalse);
    });
  });

  group('searchMatchesElsewhere', () {
    test('points a search from the wrong category to the right one', () {
      expect(
        searchMatchesElsewhere(
          _photos,
          query: 'filoli',
          categoryIndex: _hiking,
        ),
        [(categoryIndex: _museums, count: 2)],
      );
    });

    test('matches categories as the feed does, ignoring case and spaces', () {
      expect(
        searchMatchesElsewhere(_photos, query: 'house', categoryIndex: _hiking),
        [(categoryIndex: _museums, count: 3)],
      );
    });

    test('puts the rest of the category first when a tab hides matches', () {
      expect(
        searchMatchesElsewhere(
          [..._photos, _photo('f3', 'Filoli Trail')],
          query: 'filoli',
          categoryIndex: _hiking,
          location: 'Vasona Lake',
        ),
        [
          (categoryIndex: _hiking, count: 1),
          (categoryIndex: _museums, count: 2),
        ],
      );
    });

    test('leaves out what the tab being shown already shows', () {
      expect(
        searchMatchesElsewhere(
          _photos,
          query: 'rancho',
          categoryIndex: _hiking,
        ),
        isEmpty,
      );
      expect(
        searchMatchesElsewhere(
          _photos,
          query: 'rancho',
          categoryIndex: _hiking,
          location: 'Rancho San Antonio',
        ),
        isEmpty,
      );
    });

    test('is empty with no search, or no match anywhere', () {
      expect(
        searchMatchesElsewhere(_photos, query: '', categoryIndex: _hiking),
        isEmpty,
      );
      expect(
        searchMatchesElsewhere(_photos, query: 'zzz', categoryIndex: _hiking),
        isEmpty,
      );
    });
  });

  group('SearchElsewhere', () {
    Future<({List<int> categories, int allLocations})> pumpAndTap(
      WidgetTester tester, {
      required String query,
      String? location,
      required String tap,
    }) async {
      final categories = <int>[];
      var allLocations = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchElsewhere(
              query: query,
              categoryIndex: _hiking,
              location: location,
              onCategoryChanged: categories.add,
              onAllLocations: () => allLocations++,
              photos: () =>
                  Stream.value([..._photos, _photo('f3', 'Filoli Trail')]),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text(tap));
      return (categories: categories, allLocations: allLocations);
    }

    testWidgets('switches to the category that has the photos', (tester) async {
      final tapped = await pumpAndTap(
        tester,
        query: 'filoli',
        location: 'Vasona Lake',
        tap: 'Show 2 photos in Museums - Historic Sites',
      );
      expect(find.text('Show 1 photo in all of Hiking Areas'), findsOneWidget);
      expect(tapped.categories, [_museums]);
      expect(tapped.allLocations, 0);
    });

    testWidgets('goes back to "All" for the rest of the category', (
      tester,
    ) async {
      final tapped = await pumpAndTap(
        tester,
        query: 'filoli',
        location: 'Vasona Lake',
        tap: 'Show 1 photo in all of Hiking Areas',
      );
      expect(tapped.categories, isEmpty);
      expect(tapped.allLocations, 1);
    });

    testWidgets('shows nothing when nowhere else matches', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchElsewhere(
              query: 'zzz',
              categoryIndex: _hiking,
              location: null,
              onCategoryChanged: (_) {},
              onAllLocations: () {},
              photos: () => Stream.value(_photos),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(OutlinedButton), findsNothing);
    });
  });
}
