import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/failure_message.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/dialogs.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/text_limit.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../data/study_repository.dart';
import '../domain/study.dart';
import 'study_providers.dart';

/// A note reads in the direction of its own language.
class NoteText extends StatelessWidget {
  const NoteText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      CourseText(text, isArabic: Bidi.detectRtlDirectionality(text));
}

/// The user's own note below a lesson. Written in place, because a dialog
/// would cover the player.
class NoteSection extends ConsumerStatefulWidget {
  const NoteSection({required this.lessonId, super.key});

  final String lessonId;

  @override
  ConsumerState<NoteSection> createState() => _NoteSectionState();
}

class _NoteSectionState extends ConsumerState<NoteSection>
    with SubmitState, AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();
  var _isEditing = false;
  var _saved = '';

  /// Scrolling away must not lose what was typed.
  @override
  bool get wantKeepAlive => _isEditing;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _edit(String body) {
    setState(() {
      _isEditing = true;
      _text.text = _saved = body;
    });
    updateKeepAlive();
  }

  void _close() {
    setState(() {
      _isEditing = false;
      failure = null;
    });
    updateKeepAlive();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final done = await submit(
      () => ref
          .read(studyRepositoryProvider)
          .saveNote(widget.lessonId, _text.text),
    );
    if (!done || !mounted) return;
    ref
      ..invalidate(noteProvider(widget.lessonId))
      ..invalidate(notesProvider);
    _close();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final value = ref.watch(noteProvider(widget.lessonId));
    final note = value.value;
    return UnsavedGuard(
      isDirty: _isEditing && _text.text != _saved,
      child: Padding(
        padding: const EdgeInsets.only(top: Spacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: _isEditing
              ? [
                  TextField(
                    controller: _text,
                    enabled: !busy,
                    onChanged: (_) => setState(() {}),
                    maxLength: LessonNote.maxBody,
                    inputFormatters: const [TextLimit(LessonNote.maxBody)],
                    buildCounter: textLimitCounter(_text, LessonNote.maxBody),
                    keyboardType: TextInputType.multiline,
                    minLines: 3,
                    maxLines: 10,
                    decoration: InputDecoration(
                      labelText: l10n.noteTitle,
                      helperText: l10n.notePrivate,
                      helperMaxLines: 2,
                      alignLabelWithHint: true,
                    ),
                  ),
                  if (failure case final failure?) FailureText(failure),
                  BusyButton(
                    label: l10n.noteSave,
                    busy: busy,
                    onPressed: _save,
                  ),
                  TextButton(
                    onPressed: busy ? null : _close,
                    child: Text(l10n.commonCancel),
                  ),
                ]
              : value.hasError && !value.isLoading
              ? [
                  Text(failureMessage(asFailure(value.error!), l10n)),
                  TextButton(
                    onPressed: () =>
                        ref.invalidate(noteProvider(widget.lessonId)),
                    child: Text(l10n.commonRetry),
                  ),
                ]
              : note == null
              ? [
                  OutlinedButton.icon(
                    onPressed: value.isLoading ? null : () => _edit(''),
                    icon: const Icon(Icons.edit_note),
                    label: Text(l10n.noteAdd),
                  ),
                ]
              : [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Spacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Spacing.sm,
                        children: [
                          Text(
                            l10n.noteTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          NoteText(note),
                          TextButton(
                            onPressed: () => _edit(note),
                            child: Text(l10n.noteEdit),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
        ),
      ),
    );
  }
}
