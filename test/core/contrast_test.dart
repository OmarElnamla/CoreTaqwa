import 'package:coretaqwa/core/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

/// Keeps the palette readable (WCAG AA). A new color that is too faint fails
/// here, before anyone sees it.
void main() {
  for (final brightness in Brightness.values) {
    test('text and borders are readable, ${brightness.name}', () {
      final theme = AppTheme.build(brightness, isArabic: true);
      final c = theme.colorScheme;
      final brand = theme.extension<BrandColors>()!;
      final pages = {
        'page': c.surface,
        'card': c.surfaceContainerLowest,
        'panel': c.surfaceContainer,
      };
      void check(String name, Color front, Color back, double least) => expect(
        contrast(front, back),
        greaterThanOrEqualTo(least),
        reason: name,
      );
      for (final MapEntry(:key, :value) in pages.entries) {
        check('text on $key', c.onSurface, value, 4.5);
        check('quiet text on $key', c.onSurfaceVariant, value, 4.5);
        check('links on $key', c.primary, value, 4.5);
        check('errors on $key', c.error, value, 4.5);
        check('time on $key', c.tertiary, value, 4.5);
        check('borders of buttons on $key', c.outline, value, 3);
      }
      check('header', brand.onHeader, brand.header, 4.5);
      check('button', c.onPrimary, c.primary, 4.5);
      check('chosen', c.onPrimaryContainer, c.primaryContainer, 4.5);
      check('quiet text, chosen', c.onSurfaceVariant, c.primaryContainer, 4.5);
      check('selected tab', c.onSecondaryContainer, c.secondaryContainer, 4.5);
      check('time tag', c.onTertiaryContainer, c.tertiaryContainer, 4.5);
      check('error box', c.onErrorContainer, c.errorContainer, 4.5);
      check('error button', c.onError, c.error, 4.5);
    });
  }
}
