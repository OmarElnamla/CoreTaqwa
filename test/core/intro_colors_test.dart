import 'package:coretaqwa/core/theme/intro_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('codes of colors', () {
    expect(IntroColor.fromCode('olive'), IntroColor.olive);
    expect(IntroColor.fromCode('unknown'), IntroColor.teal);
    expect(IntroColor.fromCode('#0A0B0C').code, '#0A0B0C');
    expect(IntroColor.fromCode('#0A0B0C').isPreset, isFalse);
    expect(colorFromHex('12345'), isNull);
    expect(hexOf(const Color(0xFF00000F)), '00000F');
  });

  testWidgets('text on any color has a contrast of at least 4.5', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Builder(
        builder: (inner) {
          context = inner;
          return const SizedBox();
        },
      ),
    );
    double contrast(IntroColor color) {
      final a = color.background(context).computeLuminance() + 0.05;
      final b = color.foreground(context).computeLuminance() + 0.05;
      return a > b ? a / b : b / a;
    }

    for (final preset in IntroColor.presets) {
      expect(contrast(preset), greaterThan(4.5));
    }
    for (var red = 0; red < 256; red += 15) {
      for (var green = 0; green < 256; green += 15) {
        for (var blue = 0; blue < 256; blue += 15) {
          final color = IntroColor.custom(
            Color.fromARGB(255, red, green, blue),
          );
          expect(contrast(color), greaterThan(4.5), reason: color.code);
        }
      }
    }
  });
}
