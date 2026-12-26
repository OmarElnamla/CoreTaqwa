import 'dart:convert';

import '../../../core/errors/app_failure.dart';

/// Checks done on the phone for quick feedback. The server checks again.
abstract final class AuthValidation {
  static const codeLength = 6;

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _letter = RegExp('[A-Za-z]');
  static final _digit = RegExp('[0-9]');

  static String normalizeEmail(String value) => value.trim().toLowerCase();

  static ValidationReason? email(String value) =>
      _email.hasMatch(normalizeEmail(value))
      ? null
      : ValidationReason.invalidEmail;

  static ValidationReason? password(String value) {
    final valid =
        value.length >= 8 &&
        // The server's limit.
        utf8.encode(value).length <= 72 &&
        _letter.hasMatch(value) &&
        _digit.hasMatch(value);
    return valid ? null : ValidationReason.weakPassword;
  }

  /// Turns Arabic and Persian digits into 0-9 and drops everything else.
  static String normalizeCode(String value) {
    final result = StringBuffer();
    for (final rune in value.runes) {
      final digit = switch (rune) {
        >= 0x30 && <= 0x39 => rune - 0x30,
        >= 0x0660 && <= 0x0669 => rune - 0x0660,
        >= 0x06F0 && <= 0x06F9 => rune - 0x06F0,
        _ => null,
      };
      if (digit != null) result.write(digit);
    }
    return result.toString();
  }
}
