import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/intro_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Lets the user choose any color. Null when they close it.
Future<Color?> showColorPicker(BuildContext context, Color initial) =>
    showModalBottomSheet<Color>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ColorPicker(initial: initial),
    );

class _ColorPicker extends StatefulWidget {
  const _ColorPicker({required this.initial});

  final Color initial;

  @override
  State<_ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<_ColorPicker> {
  late var _color = HSVColor.fromColor(widget.initial);
  late final _code = TextEditingController(text: hexOf(widget.initial));

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _slide(HSVColor color) => setState(() {
    _color = color;
    _code.text = hexOf(color.toColor());
  });

  void _type(String text) {
    if (colorFromHex(text) case final color?) {
      setState(() => _color = HSVColor.fromColor(color));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final chosen = IntroColor.custom(_color.toColor());
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Spacing.md,
        0,
        Spacing.md,
        Spacing.md + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.md,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.colorPickerTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: chosen.background(context),
              borderRadius: Radii.lg,
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Spacing.lg),
              child: Text(
                l10n.colorPickerSample,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: chosen.foreground(context),
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          _Channel(
            label: l10n.colorPickerHue,
            value: _color.hue / 360,
            colors: [
              for (var hue = 0; hue <= 360; hue += 60)
                HSVColor.fromAHSV(1, hue.toDouble(), 1, 1).toColor(),
            ],
            onChanged: (value) => _slide(_color.withHue(value * 360)),
          ),
          _Channel(
            label: l10n.colorPickerStrength,
            value: _color.saturation,
            colors: [
              _color.withSaturation(0).toColor(),
              _color.withSaturation(1).toColor(),
            ],
            onChanged: (value) => _slide(_color.withSaturation(value)),
          ),
          _Channel(
            label: l10n.colorPickerBrightness,
            value: _color.value,
            colors: [Colors.black, _color.withValue(1).toColor()],
            onChanged: (value) => _slide(_color.withValue(value)),
          ),
          TextField(
            controller: _code,
            onChanged: _type,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9A-Fa-f]')),
              LengthLimitingTextInputFormatter(6),
            ],
            decoration: InputDecoration(
              labelText: l10n.colorPickerCode,
              helperText: l10n.colorPickerCodeHelp,
              helperMaxLines: 2,
              prefixText: '#',
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _color.toColor()),
            child: Text(l10n.colorPickerUse),
          ),
        ],
      ),
    );
  }
}

/// One part of the color, from 0 to 1, above a bar that shows what it does.
class _Channel extends StatelessWidget {
  const _Channel({
    required this.label,
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  final String label;
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ExcludeSemantics(child: Text(label)),
      Semantics(
        label: label,
        child: Slider(
          value: value.clamp(0, 1),
          onChanged: onChanged,
          semanticFormatterCallback: (value) => '${(value * 100).round()}%',
        ),
      ),
      Padding(
        // As wide as the track of the slider.
        padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: Radii.md,
            gradient: LinearGradient(
              begin: AlignmentDirectional.centerStart,
              end: AlignmentDirectional.centerEnd,
              colors: colors,
            ),
          ),
          child: const SizedBox(height: Spacing.md),
        ),
      ),
    ],
  );
}
