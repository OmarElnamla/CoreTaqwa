import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'tag.dart';

/// When a limited course closes, for example "Closes in 3 days".
class ClosingTag extends StatelessWidget {
  const ClosingTag({required this.closesAt, super.key});

  final DateTime closesAt;

  @override
  Widget build(BuildContext context) => Tag(
    icon: Icons.schedule,
    tone: TagTone.time,
    label: closingText(
      closesAt.difference(DateTime.now()),
      AppLocalizations.of(context),
    ),
  );
}

/// The exact closing time, for pages with more room than a card.
class ClosingTimeTag extends StatelessWidget {
  const ClosingTimeTag({required this.closesAt, super.key});

  final DateTime closesAt;

  @override
  Widget build(BuildContext context) => Tag(
    icon: Icons.schedule,
    tone: TagTone.time,
    label: AppLocalizations.of(context)
        .courseClosesAt(dayAndTime(closesAt, context)),
  );
}

/// When a course that is not open yet opens.
class OpeningTag extends StatelessWidget {
  const OpeningTag({required this.opensAt, super.key});

  final DateTime opensAt;

  @override
  Widget build(BuildContext context) => Tag(
    icon: Icons.event_outlined,
    tone: TagTone.time,
    label: AppLocalizations.of(context)
        .courseOpensAt(dayAndTime(opensAt, context)),
  );
}

/// Whole hours on the last day, whole days before that.
String closingText(Duration left, AppLocalizations l10n) {
  final hours = (left.inSeconds / Duration.secondsPerHour).ceil();
  if (hours <= 0) return l10n.courseClosed;
  if (hours < 24) return l10n.courseClosesHours(hours);
  return l10n.courseClosesDays((hours / 24).round());
}

/// For example "Fri, Jan 8 at 6:00 PM", in the time zone of the phone. Another
/// year than this one is written out. Flutter writes Arabic dates with other
/// digits than times, so both get the digits that the rest of the app uses.
String dayAndTime(DateTime time, BuildContext context) {
  final local = time.toLocal();
  final material = MaterialLocalizations.of(context);
  final day = local.year == DateTime.now().year
      ? material.formatMediumDate(local)
      : material.formatFullDate(local);
  return AppLocalizations.of(context).dayAtTime(
    day.replaceAllMapped(
      RegExp('[٠-٩]'),
      (digit) => '${digit[0]!.codeUnitAt(0) - '٠'.codeUnitAt(0)}',
    ),
    material.formatTimeOfDay(
      TimeOfDay.fromDateTime(local),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    ),
  );
}
