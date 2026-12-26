import '../../../core/errors/app_failure.dart';

abstract final class Nickname {
  static const maxLength = 20;

  /// Same rule as the `profiles_nickname_format` database constraint.
  static final _format = RegExp(
    r'^[A-Za-z0-9_\u0621-\u063A\u0641-\u064A\u0660-\u0669]{3,20}$',
  );

  static ValidationReason? validate(String value) =>
      _format.hasMatch(value.trim()) ? null : ValidationReason.nicknameInvalid;
}
