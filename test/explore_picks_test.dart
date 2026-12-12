import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/core/utils/explore_picks.dart';

PhotoPost _photo({
  required String id,
  required String location,
  required int hearts,
  String category = 'Hiking Areas',
}) {
  return PhotoPost(
    id: id,
    imageUrl: 'https://example.test/$id.jpg',
    location: Location(
      id: location.toLowerCase(),
      name: location,
      postCount: 0,
      category: category,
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
    category: category,
  );
}

void main() {
  test('takes the most-liked photo from each location', () {
    final photos = [
      _photo(id: 'a1', location: 'Vasona Lake', hearts: 1),
      _photo(id: 'a2', location: 'Vasona Lake', hearts: 9),
      _photo(id: 'b1', location: 'Rancho', hearts: 4),
      _photo(id: 'b2', location: 'Rancho', hearts: 2),
    ];

    final picks = photos.topLikedPerLocation(perLocation: 1);

    expect(picks.map((p) => p.id).toSet(), {'a2', 'b1'});
  });

  test(
    'every location is represented regardless of how many photos it has',
    () {
      final photos = [
        for (var i = 0; i < 50; i++)
          _photo(id: 'busy$i', location: 'Busy Place', hearts: i),
        _photo(id: 'quiet1', location: 'Quiet Place', hearts: 0),
      ];

      final picks = photos.topLikedPerLocation(perLocation: 2);

      // The busy location contributes 2, not 50 — a quiet location is never
      // crowded off the Explore feed.
      expect(picks.where((p) => p.location.name == 'Busy Place').length, 2);
      expect(picks.where((p) => p.location.name == 'Quiet Place').length, 1);
    },
  );

  test('perLocation caps how many each location contributes', () {
    final photos = [
      for (var i = 0; i < 5; i++)
        _photo(id: 'p$i', location: 'One Spot', hearts: i),
    ];

    expect(photos.topLikedPerLocation(perLocation: 3).length, 3);
    expect(photos.topLikedPerLocation(perLocation: 1).length, 1);
  });

  test('picks the top by hearts, not by arrival order', () {
    final photos = [
      _photo(id: 'low', location: 'Spot', hearts: 0),
      _photo(id: 'high', location: 'Spot', hearts: 100),
      _photo(id: 'mid', location: 'Spot', hearts: 50),
    ];

    final picks = photos.topLikedPerLocation(perLocation: 2);
    expect(picks.map((p) => p.id).toSet(), {'high', 'mid'});
  });

  test('picks come most-liked first, across every location', () {
    final photos = [
      _photo(id: 'a1', location: 'Vasona Lake', hearts: 3),
      _photo(id: 'a2', location: 'Vasona Lake', hearts: 1),
      _photo(id: 'b1', location: 'Filoli', hearts: 7),
      _photo(id: 'b2', location: 'Filoli', hearts: 0),
      _photo(id: 'c1', location: 'Rancho', hearts: 2),
    ];

    final picks = photos.topLikedPerLocation(perLocation: 2);
    expect(picks.map((p) => p.id), ['b1', 'a1', 'c1', 'a2', 'b2']);
  });

  test('photos with a blank location name are skipped', () {
    final photos = [
      _photo(id: 'blank', location: '   ', hearts: 10),
      _photo(id: 'real', location: 'Real Place', hearts: 1),
    ];

    final picks = photos.topLikedPerLocation();
    expect(picks.map((p) => p.id), ['real']);
  });

  test('only the app\'s categories, however the names are cased', () {
    final photos = [
      _photo(id: 'hike', location: 'Vasona Lake', hearts: 1),
      _photo(
        id: 'museum',
        location: 'Forbes Mill',
        hearts: 0,
        category: ' museums - historic sites',
      ),
      // Old seeded sample data sat in categories the app no longer has.
      _photo(
        id: 'stray',
        location: 'Marin Headlands',
        hearts: 167,
        category: 'Historic Sites',
      ),
    ];

    final picks = photos.topLikedPerLocation(
      categories: ['Hiking Areas', 'Museums - Historic Sites'],
    );
    expect(picks.map((p) => p.id), ['hike', 'museum']);
  });

  test('an empty feed yields no picks', () {
    expect(<PhotoPost>[].topLikedPerLocation(), isEmpty);
  });

  group('topLikedAt', () {
    final photos = [
      _photo(id: 'v1', location: 'Vasona Lake', hearts: 2),
      _photo(id: 'v2', location: 'Vasona Lake', hearts: 7),
      _photo(id: 'v3', location: ' vasona lake', hearts: 0),
      _photo(id: 'v4', location: 'Vasona Lake', hearts: 4),
      _photo(id: 'r1', location: 'Rancho', hearts: 50),
    ];

    test('the three best-liked photos at the place, most likes first', () {
      expect(photos.topLikedAt('Vasona Lake').map((p) => p.id), [
        'v2',
        'v4',
        'v1',
      ]);
    });

    test('matches the name however it is cased or spaced', () {
      expect(
        photos.topLikedAt('VASONA LAKE ', count: 10).map((p) => p.id),
        containsAll(['v1', 'v2', 'v3', 'v4']),
      );
    });

    test('fewer when the place has fewer, none for an unknown place', () {
      expect(photos.topLikedAt('Rancho').map((p) => p.id), ['r1']);
      expect(photos.topLikedAt('Filoli'), isEmpty);
    });
  });
}
