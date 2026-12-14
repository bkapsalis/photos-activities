import 'package:bills_bay_area/features/profile/change_name_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('nameProblem', () {
    test('accepts an ordinary name, tidied', () {
      expect(nameProblem('  Ann   Lee ', moderator: false), isNull);
      expect(tidyName('  Ann   Lee '), 'Ann Lee');
    });

    test('needs something, and not too much', () {
      expect(nameProblem('   ', moderator: false), 'Enter a name.');
      expect(nameProblem('a' * 41, moderator: false), contains('40'));
      expect(nameProblem('a' * 40, moderator: false), isNull);
    });

    test("keeps the moderator's and the AI's names, and guest tags, for "
        'them', () {
      for (final name in [
        'Bill Kapsalis',
        'bill  KAPSALIS',
        'AI Naturalist',
        'Moderator',
        'admin',
        'Guest 4f2a',
      ]) {
        expect(nameProblem(name, moderator: false), isNotNull, reason: name);
      }
      expect(nameProblem('Bill Kapsalis', moderator: true), isNull);
      expect(nameProblem('Bill K.', moderator: false), isNull);
    });
  });

  group('ChangeNameDialog', () {
    Future<List<String?>> open(
      WidgetTester tester, {
      Future<String?> Function(String name)? save,
    }) async {
      final saved = <String>[];
      final closedWith = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                closedWith.add(
                  await showDialog<String>(
                    context: context,
                    builder: (_) => ChangeNameDialog(
                      current: 'ann.lee',
                      moderator: false,
                      save:
                          save ??
                          (name) async {
                            saved.add(name);
                            return null;
                          },
                    ),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      return closedWith;
    }

    testWidgets('saves the tidied name and closes with it', (tester) async {
      final closedWith = await open(tester);
      expect(find.text('ann.lee'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '  Ann  Lee ');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(closedWith, ['Ann Lee']);
      expect(find.byType(ChangeNameDialog), findsNothing);
    });

    testWidgets('a kept name is refused without saving', (tester) async {
      var saves = 0;
      await open(
        tester,
        save: (_) async {
          saves++;
          return null;
        },
      );

      await tester.enterText(find.byType(TextField), 'Bill Kapsalis');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(saves, 0);
      expect(find.textContaining('kept for someone else'), findsOneWidget);
      expect(find.byType(ChangeNameDialog), findsOneWidget);
    });

    testWidgets('stays open saying why when saving fails', (tester) async {
      final closedWith = await open(
        tester,
        save: (_) async => 'Your name was not changed. Please try again.',
      );

      await tester.enterText(find.byType(TextField), 'Ann Lee');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(closedWith, isEmpty);
      expect(
        find.text('Your name was not changed. Please try again.'),
        findsOneWidget,
      );
    });

    testWidgets('the same name closes without saving', (tester) async {
      var saves = 0;
      final closedWith = await open(
        tester,
        save: (_) async {
          saves++;
          return null;
        },
      );

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(saves, 0);
      expect(closedWith, [null]);
    });
  });
}
