import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';

/// How much of a course is complete, as a bar and in words.
class ProgressSummary extends StatelessWidget {
  const ProgressSummary({required this.done, required this.total, super.key});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.xs,
    children: [
      // The words below say the same.
      ExcludeSemantics(
        child: LinearProgressIndicator(value: total == 0 ? 0 : done / total),
      ),
      Text(
        AppLocalizations.of(context).learningProgress(done, total),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
