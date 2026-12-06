import 'package:bills_bay_area/features/auth/auth_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the eye button shows the password and hides it again', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'secret');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PasswordField(controller: controller)),
      ),
    );
    bool obscured() =>
        tester.widget<TextField>(find.byType(TextField)).obscureText;

    expect(obscured(), isTrue);
    await tester.tap(find.byTooltip(PasswordField.showTooltip));
    await tester.pump();
    expect(obscured(), isFalse);

    await tester.tap(find.byTooltip(PasswordField.hideTooltip));
    await tester.pump();
    expect(obscured(), isTrue);
    expect(controller.text, 'secret');
  });
}
