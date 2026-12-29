import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'brand_header.dart';

/// The top of a tab: a large title on a flat header, and [child] below it.
class BrandTitle extends StatelessWidget {
  const BrandTitle(this.title, {this.child, this.decoration, super.key});

  final String title;
  final Widget? child;

  /// A small picture at the end of the title, shown only where it fits next to
  /// the title, so that it never covers text.
  final Widget? decoration;
  static const _decorationWidth = 128.0;

  @override
  Widget build(BuildContext context) => BrandHeader(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.md,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final style = Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: BrandColors.of(context).onHeader);
            final heading = Semantics(
              header: true,
              child: Text(title, style: style),
            );
            final decoration = this.decoration;
            if (decoration == null) return heading;
            final painter = TextPainter(
              text: TextSpan(text: title, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
            )..layout();
            final fits =
                !painter.didExceedMaxLines &&
                painter.width + Spacing.lg + _decorationWidth <=
                    constraints.maxWidth;
            painter.dispose();
            if (!fits) return heading;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: heading),
                decoration,
              ],
            );
          },
        ),
        ?child,
      ],
    ),
  );
}
