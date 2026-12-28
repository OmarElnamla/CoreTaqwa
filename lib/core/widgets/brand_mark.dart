import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';

/// The name of the app, for use on a brand background.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final color = BrandColors.of(context).onHeader;
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Spacing.sm,
      children: [
        Icon(Icons.school_outlined, size: Sizes.icon, color: color),
        Text(
          AppLocalizations.of(context).appName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(color: color),
        ),
      ],
    );
  }
}
