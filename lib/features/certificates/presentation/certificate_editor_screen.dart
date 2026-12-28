import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/certificates/certificate_design.dart';
import '../../../core/certificates/certificate_view.dart';
import '../../../core/pictures/picture_picker.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../creator/domain/managed_course.dart';
import '../../creator/presentation/creator_providers.dart';
import '../data/certificate_repository.dart';
import 'certificate_providers.dart';

/// Where a creator chooses how the certificate of a course looks.
class CertificateEditorScreen extends ConsumerWidget {
  const CertificateEditorScreen({required this.courseId, super.key});

  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final course = ref.watch(managedCourseProvider(courseId));
    final design = ref.watch(certificateDesignProvider(courseId));
    if (course.value case final course? when design.hasValue) {
      if (course.status.isEditable) {
        return _Editor(course: course, saved: design.value);
      }
    }
    final error = course.error ?? design.error;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.certificateTitle)),
      body: course.isLoading || design.isLoading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? ErrorView(
              error: error,
              onRetry: () => ref
                ..invalidate(managedCourseProvider(courseId))
                ..invalidate(certificateDesignProvider(courseId)),
            )
          : MessageView(
              icon: Icons.visibility_off_outlined,
              message: l10n.courseUnavailable,
            ),
    );
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.course, required this.saved});

  final ManagedCourse course;

  /// Null when the course gives no certificate yet.
  final CertificateDesign? saved;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> with SubmitState {
  late var _design =
      widget.saved ??
      const CertificateDesign(template: CertificateTemplate.classic);

  /// Kept while a design of the app is looked at.
  late Uint8List? _picture = widget.saved?.picture;

  void _change(CertificateDesign design) => setState(() => _design = design);

  Future<void> _choosePicture() async {
    Uint8List? picture;
    final done = await submit(
      () async => picture = await ref.read(certificatePickerProvider)(),
    );
    if (!done || !mounted) return;
    if (picture case final picture?) {
      _picture = picture;
      _change(_design.withPicture(picture));
    }
  }

  Future<void> _save(CertificateDesign? design) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final courseId = widget.course.id;
    final done = await submit(
      () =>
          ref.read(certificateRepositoryProvider).saveDesign(courseId, design),
    );
    if (!done || !mounted) return;
    ref
      ..invalidate(certificateDesignProvider(courseId))
      ..invalidate(managedCourseProvider(courseId));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          design == null ? l10n.certificateRemoved : l10n.certificateSaved,
        ),
      ),
    );
    context.go(Routes.editCourse(courseId));
  }

  Future<void> _remove() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showConfirmation(
      context,
      title: l10n.certificateRemove,
      body: l10n.certificateRemoveBody,
      confirm: l10n.certificateRemove,
      isDestructive: true,
    );
    if (confirmed && mounted) await _save(null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isUploaded = _design.picture != null;
    final view = CertificateView(
      design: _design,
      text: (
        name: l10n.certificateSampleName,
        courseTitle: widget.course.details.title,
        creatorNickname: widget.course.creatorNickname,
        isArabic: widget.course.isArabic,
        date: DateTime.now(),
      ),
    );
    return FormPage(
      title: l10n.certificateTitle,
      children: [
        Text(l10n.certificateEditorIntro),
        if (isUploaded) ...[
          Text(l10n.certificatePlaceHint),
          _NamePlacer(design: _design, onChanged: _change, child: view),
        ] else
          ExcludeSemantics(child: view),
        _Choice(
          title: l10n.certificateDesign,
          children: [
            for (final template in CertificateTemplate.values)
              ChoiceChip(
                label: Text(switch (template) {
                  CertificateTemplate.classic => l10n.certificateClassic,
                  CertificateTemplate.modern => l10n.certificateModern,
                  CertificateTemplate.night => l10n.certificateNight,
                }),
                selected: _design.template == template,
                onSelected: busy
                    ? null
                    : (_) => _change(_design.withTemplate(template)),
              ),
            ChoiceChip(
              label: Text(l10n.certificateOwnPicture),
              selected: isUploaded,
              onSelected: busy
                  ? null
                  : (_) => switch (_picture) {
                      final picture? => _change(_design.withPicture(picture)),
                      _ => _choosePicture(),
                    },
            ),
          ],
        ),
        if (isUploaded) ...[
          OutlinedButton.icon(
            onPressed: busy ? null : _choosePicture,
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(l10n.certificateChangePicture),
          ),
          Text(l10n.certificatePictureNote),
        ],
        _Choice(
          title: l10n.certificateFont,
          children: [
            for (final font in CertificateFont.values)
              ChoiceChip(
                label: Text(switch (font) {
                  CertificateFont.plex => l10n.certificateFontPlex,
                  CertificateFont.amiri => l10n.certificateFontAmiri,
                  CertificateFont.kufi => l10n.certificateFontKufi,
                  CertificateFont.ruqaa => l10n.certificateFontRuqaa,
                }, style: TextStyle(fontFamily: font.family)),
                selected: _design.font == font,
                onSelected: (_) => _change(_design.copyWith(font: font)),
              ),
          ],
        ),
        if (isUploaded) ...[
          _Titled(
            title: l10n.certificateSize,
            child: Slider(
              value: _design.nameSize,
              min: CertificateDesign.minSize,
              max: CertificateDesign.maxSize,
              semanticFormatterCallback: (value) => '${(value * 100).round()}%',
              onChanged: (size) => _change(_design.copyWith(nameSize: size)),
            ),
          ),
          _Choice(
            title: l10n.certificateColor,
            children: [
              for (final (color, label) in [
                (0x1B1B1B, l10n.colorBlack),
                (0xFFFFFF, l10n.colorWhite),
                (0x0F4C3A, l10n.colorGreen),
                (0xB8862B, l10n.colorGold),
                (0x1F4E8C, l10n.colorBlue),
                (0xA3262A, l10n.colorRed),
              ])
                ChoiceChip(
                  avatar: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xFF000000 | color),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    child: const SizedBox.square(dimension: 18),
                  ),
                  label: Text(label),
                  selected: _design.nameColor == color,
                  onSelected: (_) =>
                      _change(_design.copyWith(nameColor: color)),
                ),
            ],
          ),
        ],
        if (failure case final failure?) FailureText(failure),
        BusyButton(
          label: l10n.certificateSave,
          busy: busy,
          onPressed: () => _save(_design),
        ),
        if (widget.saved != null)
          TextButton(
            onPressed: busy ? null : _remove,
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            child: Text(l10n.certificateRemove),
          ),
      ],
    );
  }
}

/// Moves the name to where the picture is touched.
class _NamePlacer extends StatelessWidget {
  const _NamePlacer({
    required this.design,
    required this.onChanged,
    required this.child,
  });

  final CertificateDesign design;
  final ValueChanged<CertificateDesign> onChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String percent(double part) => '${(part * 100).round()}%';
    // Screen readers move the name up and down with a swipe.
    final up = design.copyWith(nameY: design.nameY - 0.05);
    final down = design.copyWith(nameY: design.nameY + 0.05);
    return Semantics(
      label: l10n.certificatePlace,
      value: percent(design.nameY),
      increasedValue: percent(down.nameY),
      decreasedValue: percent(up.nameY),
      onIncrease: () => onChanged(down),
      onDecrease: () => onChanged(up),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final height = width / CertificateView.aspectRatioOf(design);
          void move(Offset at) => onChanged(
            design.copyWith(nameX: at.dx / width, nameY: at.dy / height),
          );
          // Takes every touch at once, so the page does not scroll instead.
          return RawGestureDetector(
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              onPointerDown: (event) => move(event.localPosition),
              onPointerMove: (event) => move(event.localPosition),
              child: child,
            ),
          );
        },
      ),
    );
  }
}

class _Titled extends StatelessWidget {
  const _Titled({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.sm,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleMedium),
      child,
    ],
  );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Titled(
    title: title,
    child: Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.xs,
      children: children,
    ),
  );
}
