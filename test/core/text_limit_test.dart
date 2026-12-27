import 'package:coretaqwa/core/widgets/text_limit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('vowel marks count, as they do in the database', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: TextField(
            controller: controller,
            maxLength: 6,
            inputFormatters: const [TextLimit(6)],
            buildCounter: textLimitCounter(controller, 6),
          ),
        ),
      ),
    );
    // Three letters, each with a mark: three characters, six code points.
    await tester.enterText(find.byType(TextField), 'كَتَبَ');
    await tester.pump();
    expect(find.text('6/6'), findsOneWidget);

    // Typing more changes nothing.
    await tester.enterText(find.byType(TextField), 'كَتَبَت');
    expect(controller.text, 'كَتَبَ');
  });

  test('a long paste is cut and the cursor stays inside the text', () {
    const pasted = TextEditingValue(
      text: 'abcdefgh',
      selection: TextSelection.collapsed(offset: 8),
    );
    final value = const TextLimit(5)
        .formatEditUpdate(TextEditingValue.empty, pasted);
    expect(value.text, 'abcde');
    expect(value.selection.end, 5);
  });
}
