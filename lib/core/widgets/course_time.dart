import '../../l10n/generated/app_localizations.dart';

/// "1 hour 30 minutes" in the language of the app.
String courseTimeText(int minutes, AppLocalizations l10n) {
  final hours = l10n.timeHours(minutes ~/ 60);
  final rest = l10n.timeMinutes(minutes % 60);
  if (minutes < 60) return rest;
  return minutes % 60 == 0 ? hours : l10n.timeHoursAndMinutes(hours, rest);
}
