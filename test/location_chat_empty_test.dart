import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/core/widgets/shared_widgets.dart';
import 'package:bills_bay_area/features/chat/widgets/chat_widgets.dart';
import 'package:bills_bay_area/features/location_chat/location_chat_screen.dart';
import 'package:bills_bay_area/features/location_chat/top_photos.dart';

PhotoPost _photo(String id) => PhotoPost(
  id: id,
  imageUrl: 'https://example.test/$id.jpg',
  location: const Location(
    id: 'vasona_lake',
    name: 'Vasona Lake',
    postCount: 0,
    category: 'Hiking Areas',
  ),
  user: const UserProfile(
    id: 'u1',
    name: 'Tester',
    initials: 'T',
    avatarColor: Colors.blue,
  ),
  heartCount: 1,
  commentCount: 0,
  aspectRatio: 1,
  category: 'Hiking Areas',
);

/// A phone screen in logical pixels, with its notch or keyboard.
Future<void> _onPhone(
  WidgetTester tester, {
  required Size size,
  EdgeInsets padding = EdgeInsets.zero,
  double keyboard = 0,
  bool photos = true,
}) async {
  const ratio = 3.0;
  tester.view.devicePixelRatio = ratio;
  tester.view.physicalSize = size * ratio;
  tester.view.padding = FakeViewPadding(
    left: padding.left * ratio,
    top: padding.top * ratio,
    right: padding.right * ratio,
    bottom: padding.bottom * ratio,
  );
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard * ratio);
  addTearDown(tester.view.reset);

  // As the app's chat screen lays it out.
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text('Vasona Lake Chat'), Text('Community Discussion')],
          ),
        ),
        body: ReadableWidth(
          maxWidth: 760,
          child: Column(
            children: [
              Expanded(
                child: EmptyChat(
                  displayName: 'Vasona Lake',
                  header: photos
                      ? LocationTopPhotos(
                          locationName: 'Vasona Lake',
                          photos: () => Stream.value([
                            _photo('a'),
                            _photo('b'),
                            _photo('c'),
                          ]),
                        )
                      : null,
                ),
              ),
              ChatInputBar(
                hintText: 'Message Vasona Lake community...',
                onSend: (_) async => true,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

final _note = find.text('Be the first to chat! 💬');

/// The chat's own scrolling, not the message box's.
final _chat = find
    .descendant(of: find.byType(EmptyChat), matching: find.byType(Scrollable))
    .first;

/// Swipes the chat up as far as it goes, as a finger would.
Future<void> _scrollDown(WidgetTester tester) async {
  await tester.drag(_chat, const Offset(0, -600));
  await tester.pumpAndSettle();
}

void main() {
  group('A chat with no messages yet', () {
    // A tester saw yellow and black overflow stripes here on an iPhone
    // turned sideways: the photos alone are taller than the space left.
    testWidgets('fits an iPhone turned sideways, and scrolls to the note', (
      tester,
    ) async {
      await _onPhone(
        tester,
        size: const Size(932, 430),
        padding: const EdgeInsets.fromLTRB(59, 0, 59, 21),
      );

      expect(find.text('Most liked photos'), findsOneWidget);
      await _scrollDown(tester);
      expect(_note.hitTestable(), findsOneWidget);
    });

    testWidgets('fits a Pixel turned sideways', (tester) async {
      await _onPhone(
        tester,
        size: const Size(892, 412),
        padding: const EdgeInsets.only(left: 48),
      );
      await _scrollDown(tester);
      expect(_note.hitTestable(), findsOneWidget);
    });

    testWidgets('fits sideways with the keyboard up, photos or not', (
      tester,
    ) async {
      await _onPhone(tester, size: const Size(932, 430), keyboard: 200);
      await _scrollDown(tester);
      expect(_note.hitTestable(), findsOneWidget);

      await _onPhone(
        tester,
        size: const Size(932, 430),
        keyboard: 200,
        photos: false,
      );
      await _scrollDown(tester);
      expect(_note.hitTestable(), findsOneWidget);
    });

    testWidgets('upright with room, the note sits below the photos', (
      tester,
    ) async {
      await _onPhone(
        tester,
        size: const Size(430, 932),
        padding: const EdgeInsets.only(top: 59, bottom: 34),
      );

      expect(_note.hitTestable(), findsOneWidget);
      final photosBottom = tester
          .getBottomLeft(find.byType(LocationTopPhotos))
          .dy;
      expect(tester.getTopLeft(_note).dy, greaterThan(photosBottom));
    });
  });
}
