import '../../l10n/generated/app_localizations.dart';
import '../files/reading_time.dart';

/// "1 hour 30 minutes" in the language of the app.
String courseTimeText(int minutes, AppLocalizations l10n) {
  final hours = l10n.timeHours(minutes ~/ 60);
  final rest = l10n.timeMinutes(minutes % 60);
  if (minutes < 60) return rest;
  return minutes % 60 == 0 ? hours : l10n.timeHoursAndMinutes(hours, rest);
}

/// "About 1 to 3 hours to read" in the language of the app.
String readingTimeText(ReadingTime time, AppLocalizations l10n) {
  final (:from, :to) = time;
  return l10n.bookTimeAbout(
    from == to
        ? courseTimeText(from, l10n)
        : from % 60 == 0 && to % 60 == 0
        ? l10n.bookTimeHours(to ~/ 60, from ~/ 60)
        : l10n.bookTimeMinutes(to, from),
  );
}
