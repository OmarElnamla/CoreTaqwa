import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'brand_header.dart';

/// The top of a tab: a large title on a flat header, and [child] below it.
class BrandTitle extends StatelessWidget {
  const BrandTitle(this.title, {this.child, super.key});

  final String title;
  final Widget? child;

  @override
  Widget build(BuildContext context) => BrandHeader(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: BrandColors.of(context).onHeader),
          ),
        ),
        ?child,
      ],
    ),
  );
}
