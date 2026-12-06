import 'package:bills_bay_area/features/auth/auth_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  testWidgets('the Google logo is drawn in its four colours', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: boundary,
          child: const GoogleLogo(size: 48),
        ),
      ),
    );

    final pixels = await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final data = await image.toByteData();
      image.dispose();
      return data!;
    });
    Color at(int x, int y) {
      final i = (y * 48 + x) * 4;
      return Color.fromARGB(
        pixels!.getUint8(i + 3),
        pixels.getUint8(i),
        pixels.getUint8(i + 1),
        pixels.getUint8(i + 2),
      );
    }

    expect(at(24, 4), const Color(0xFFEA4335)); // red, along the top
    expect(at(40, 24), const Color(0xFF4285F4)); // blue, the crossbar
    expect(at(4, 24), const Color(0xFFFBBC05)); // yellow, the left side
    expect(at(24, 44), const Color(0xFF34A853)); // green, along the bottom
    expect(at(18, 24).a, 0); // and nothing in the middle
  });
}
