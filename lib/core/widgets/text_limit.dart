import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Limits text the way the database counts it.
///
/// `maxLength` alone counts an Arabic letter and its vowel mark as one, but the
/// database counts two, so it would refuse text that the field allowed.
class TextLimit extends TextInputFormatter {
  const TextLimit(this.max);

  final int max;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final characters = newValue.text.runes;
    if (characters.length <= max) return newValue;
    // Typing in a full field changes nothing. A long paste is cut.
    if (oldValue.text.runes.length == max) return oldValue;
    final text = String.fromCharCodes(characters.take(max));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(
        offset: newValue.selection.end.clamp(0, text.length),
      ),
    );
  }
}

/// The counter below a field, counted like [TextLimit].
InputCounterWidgetBuilder textLimitCounter(
  TextEditingController controller,
  int max,
) =>
    (
      context, {
      required currentLength,
      required maxLength,
      required isFocused,
    }) {
      final used = controller.text.runes.length;
      return Text(
        '$used/$max',
        style: Theme.of(context).textTheme.bodySmall,
        semanticsLabel: MaterialLocalizations.of(context)
            .remainingTextFieldCharacterCount(max - used),
      );
    };
