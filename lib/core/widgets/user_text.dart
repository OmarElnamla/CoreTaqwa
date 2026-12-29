import 'package:material_ui/material_ui.dart';

/// A text that a user wrote, in the direction of its first letter.
class UserText extends StatelessWidget {
  const UserText(this.text, {this.style, super.key});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: style, textDirection: _directionOf(text));
}

TextDirection? _directionOf(String text) {
  final first = RegExp(r'\p{L}', unicode: true).firstMatch(text)?[0];
  if (first == null) return null;
  return RegExp(r'[\u0590-\u08FF]').hasMatch(first)
      ? TextDirection.rtl
      : TextDirection.ltr;
}
