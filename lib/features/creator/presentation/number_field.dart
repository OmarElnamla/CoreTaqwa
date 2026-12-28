import 'package:material_ui/material_ui.dart';

import '../../auth/domain/auth_validation.dart';

/// Reads a whole number, also when it was typed in Arabic digits.
int? numberFrom(String text) =>
    int.tryParse(AuthValidation.normalizeCode(text));

/// A field for a whole number from 1 to [max].
class NumberField extends StatelessWidget {
  const NumberField({
    required this.controller,
    required this.label,
    required this.max,
    required this.invalid,
    this.helper,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? helper;
  final int max;

  /// Shown when the number is missing or out of range.
  final String invalid;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    textDirection: TextDirection.ltr,
    decoration: InputDecoration(labelText: label, helperText: helper),
    keyboardType: TextInputType.number,
    validator: (value) {
      final number = numberFrom(value ?? '');
      return number == null || number < 1 || number > max ? invalid : null;
    },
  );
}
