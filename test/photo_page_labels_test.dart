import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/core/utils/photo_labels.dart';
import 'package:bills_bay_area/features/picture_chat/picture_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _person = UserProfile(
  id: 'u1',
  name: 'Tester',
  initials: 'T',
  avatarColor: Colors.blue,
);

PhotoPost _photo({String? region, DateTime? takenAt}) => PhotoPost(
  id: 'p1',
  imageUrl: 'https://example.test/p1.jpg',
  location: Location(
    id: 'vasona',
    name: 'Vasona Lake',
    region: region,
    postCount: 0,
    category: 'Hiking Areas',
  ),
  user: _person,
  heartCount: 0,
  metadata: PhotoMetadata(takenAt: takenAt),
);

Comment _comment(String id, {bool ai = false}) => Comment(
  id: id,
  user: ai
      ? const UserProfile(
          id: aiNaturalistId,
          name: 'AI Naturalist',
          initials: 'AI',
          avatarColor: Colors.green,
        )
      : _person,
  text: id,
  timestamp: '',
  isAi: ai,
);

void main() {
  group('photoLabel', () {
    test('shows the day the photo was taken after the place', () {
      expect(
        photoLabel(
          _photo(region: 'Los Gatos, CA', takenAt: DateTime(2024, 3, 12, 14)),
        ),
        'Vasona Lake · Los Gatos, CA · Mar 12, 2024',
      );
    });

    test('leaves out a date the file did not carry', () {
      expect(
        photoLabel(_photo(region: 'Los Gatos, CA')),
        'Vasona Lake · Los Gatos, CA',
      );
    });

    test('leaves out a missing town with its dot', () {
      // It used to read "Vasona Lake · ".
      expect(photoLabel(_photo()), 'Vasona Lake');
      expect(
        photoLabel(_photo(region: ' ', takenAt: DateTime(2025, 7, 25))),
        'Vasona Lake · Jul 25, 2025',
      );
    });
  });

  test('takenOnLabel names the month and keeps the day as taken', () {
    expect(takenOnLabel(DateTime(2026, 1, 1)), 'Jan 1, 2026');
    expect(takenOnLabel(DateTime(2023, 12, 31, 23, 59)), 'Dec 31, 2023');
  });

  group('aiNotesFirst', () {
    test('puts the AI notes above the comments, each in its order', () {
      final ordered = aiNotesFirst([
        _comment('first'),
        _comment('heron', ai: true),
        _comment('second'),
        _comment('egret', ai: true),
      ]);
      expect(ordered.map((c) => c.id), ['heron', 'egret', 'first', 'second']);
    });

    test('leaves a conversation with no AI note as it was', () {
      final comments = [_comment('a'), _comment('b')];
      expect(aiNotesFirst(comments).map((c) => c.id), ['a', 'b']);
      expect(aiNotesFirst(const []), isEmpty);
    });
  });
}
