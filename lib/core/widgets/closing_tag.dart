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

/// Whole hours on the last day, whole days before that.
String closingText(Duration left, AppLocalizations l10n) {
  final hours = (left.inSeconds / Duration.secondsPerHour).ceil();
  if (hours <= 0) return l10n.courseClosed;
  if (hours < 24) return l10n.courseClosesHours(hours);
  return l10n.courseClosesDays((hours / 24).round());
}
