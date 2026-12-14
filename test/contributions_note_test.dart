import 'package:bills_bay_area/features/profile/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only someone who may upload is asked to share a first photo', () {
    expect(
      contributionsNote(hasAny: false, canUpload: true),
      'Share your first photo — the community starts with you.',
    );
    expect(contributionsNote(hasAny: false, canUpload: false), isNull);
  });

  test('anyone who has added something is thanked', () {
    const thanks = 'Thank you for helping people discover the Bay Area.';
    expect(contributionsNote(hasAny: true, canUpload: false), thanks);
    expect(contributionsNote(hasAny: true, canUpload: true), thanks);
  });
}
