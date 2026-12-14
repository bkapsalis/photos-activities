import 'package:bills_bay_area/core/models/models.dart';
import 'package:bills_bay_area/features/location_chat/location_chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = UserProfile(
  id: 'me',
  name: 'Me',
  initials: 'M',
  avatarColor: Colors.blue,
);
const _ann = UserProfile(
  id: 'ann',
  name: 'Ann',
  initials: 'A',
  avatarColor: Colors.green,
);

ChatMessage _message(int n, {UserProfile user = _ann}) =>
    ChatMessage(id: 'm$n', user: user, text: 'Message $n', timestamp: '1d ago');

List<ChatMessage> _messages(int count) => [
  for (var i = 0; i < count; i++) _message(i),
];

Widget _chat(List<ChatMessage> messages) => MaterialApp(
  home: Scaffold(
    body: ChatMessageList(
      messages: messages,
      locationId: 'vasona_lake',
      header: const Text('Most liked photos'),
      viewerId: 'me',
    ),
  ),
);

/// Whether [text] is drawn within the screen, not merely built.
bool _inView(WidgetTester tester, String text) {
  final found = find.text(text);
  if (found.evaluate().isEmpty) return false;
  final screen =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  return screen.contains(tester.getCenter(found));
}

void main() {
  testWidgets('a long chat opens on its newest messages', (tester) async {
    await tester.pumpWidget(_chat(_messages(40)));
    await tester.pumpAndSettle();

    expect(_inView(tester, 'Message 39'), isTrue);
    expect(_inView(tester, 'Message 0'), isFalse);
    expect(_inView(tester, 'Most liked photos'), isFalse);
  });

  testWidgets('a short chat reads from the top, under the photos', (
    tester,
  ) async {
    await tester.pumpWidget(_chat(_messages(3)));
    await tester.pumpAndSettle();

    final header = tester.getTopLeft(find.text('Most liked photos')).dy;
    expect(header, lessThan(40));
    expect(tester.getTopLeft(find.text('Message 0')).dy, greaterThan(header));
    expect(
      tester.getTopLeft(find.text('Message 2')).dy,
      greaterThan(tester.getTopLeft(find.text('Message 0')).dy),
    );
  });

  testWidgets('a message the reader sends shows up in view, even when '
      'they had scrolled up to older ones', (tester) async {
    final before = _messages(40);
    await tester.pumpWidget(_chat(before));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.pumpAndSettle();
    expect(_inView(tester, 'Message 39'), isFalse);

    await tester.pumpWidget(_chat([...before, _message(40, user: _me)]));
    await tester.pumpAndSettle();

    expect(_inView(tester, 'Message 40'), isTrue);
  });

  testWidgets("someone else's new message does not pull a reader away from "
      'older ones they are reading', (tester) async {
    final before = _messages(40);
    await tester.pumpWidget(_chat(before));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 900));
    await tester.pumpAndSettle();

    await tester.pumpWidget(_chat([...before, _message(40)]));
    await tester.pumpAndSettle();

    expect(_inView(tester, 'Message 40'), isFalse);
  });
}
