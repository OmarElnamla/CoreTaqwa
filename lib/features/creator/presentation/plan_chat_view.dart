import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/course_time.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/tag.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/course_plan.dart';

/// The conversation with the AI helper, with the course that comes out of it.
class PlanChatView extends StatefulWidget {
  const PlanChatView({
    required this.messages,
    required this.plan,
    required this.input,
    required this.inputError,
    required this.busy,
    required this.failure,
    required this.onSend,
    required this.onReview,
    required this.onStartAgain,
    required this.onReport,
    required this.onUndo,
    super.key,
  });

  final List<ChatMessage> messages;
  final CoursePlan? plan;
  final TextEditingController input;
  final String? inputError;
  final bool busy;
  final AppFailure? failure;
  final VoidCallback onSend;
  final VoidCallback onReview;
  final VoidCallback onStartAgain;
  final VoidCallback onReport;

  /// Null while there is nothing to take back.
  final VoidCallback? onUndo;

  @override
  State<PlanChatView> createState() => _PlanChatViewState();
}

class _PlanChatViewState extends State<PlanChatView> {
  final _scroll = ScrollController();
  final _lastMessage = GlobalKey();

  @override
  void initState() {
    super.initState();
    _showEnd();
  }

  @override
  void didUpdateWidget(PlanChatView old) {
    super.didUpdateWidget(old);
    if (old.busy != widget.busy || old.failure != widget.failure) _showEnd();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showEnd() {
    if (widget.messages.isEmpty) return;
    final isAnswered = !widget.busy && widget.failure == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (isAnswered && _lastMessage.currentContext != null) {
        // From its first line, because the course below it can be long.
        Scrollable.ensureVisible(_lastMessage.currentContext!);
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final messages = widget.messages;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.planTitle),
        actions: [
          if (messages.isNotEmpty)
            PopupMenuButton<VoidCallback>(
              enabled: !widget.busy,
              tooltip: l10n.chatOptions,
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: widget.onStartAgain,
                  child: Text(l10n.planAgain),
                ),
                PopupMenuItem(
                  value: widget.onReport,
                  child: Text(l10n.planReport),
                ),
              ],
            ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.maxFormWidth),
            child: Column(
              children: [
                Expanded(
                  // Not a ListView, whose end is only a guess while its rows
                  // are not built.
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.all(Spacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Spacing.md,
                      children: [
                        Text(
                          l10n.planNotice,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        _Bubble(l10n.chatWelcome, isMine: false),
                        if (messages.isEmpty) _examples(l10n),
                        for (final (index, message) in messages.indexed)
                          _Bubble(
                            message.text,
                            key: index == messages.length - 1
                                ? _lastMessage
                                : null,
                            isMine: message.isMine,
                            isNew: index == messages.length - 1,
                          ),
                        if (widget.busy) const _Thinking(),
                        if (widget.failure case final failure?)
                          FailureText(failure),
                        if (widget.plan case final plan? when !widget.busy)
                          _CourseCard(plan: plan, onReview: widget.onReview),
                        if (widget.onUndo case final onUndo? when !widget.busy)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: onUndo,
                              icon: const Icon(Icons.undo),
                              label: Text(l10n.chatUndo),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                _inputBar(l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _examples(AppLocalizations l10n) => Wrap(
    spacing: Spacing.sm,
    runSpacing: Spacing.xs,
    children: [
      for (final example in [
        l10n.chatExampleStart,
        l10n.chatExamplePlaylist,
        l10n.chatExampleQuizzes,
      ])
        ActionChip(
          label: Text(example, maxLines: 4),
          onPressed: () => widget.input.value = TextEditingValue(
            text: example,
            selection: TextSelection.collapsed(offset: example.length),
          ),
        ),
    ],
  );

  Widget _inputBar(AppLocalizations l10n) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(Spacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: Spacing.sm,
        children: [
          Expanded(
            child: TextField(
              controller: widget.input,
              enabled: !widget.busy,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: l10n.chatMessage,
                errorText: widget.inputError,
                errorMaxLines: 4,
              ),
            ),
          ),
          IconButton.filled(
            tooltip: l10n.chatSend,
            onPressed: widget.busy ? null : widget.onSend,
            icon: const Icon(Icons.arrow_upward),
          ),
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble(
    this.text, {
    required this.isMine,
    this.isNew = false,
    super.key,
  });

  final String text;
  final bool isMine;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: isMine
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: 0.88,
        child: Align(
          alignment: isMine
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          child: Semantics(
            liveRegion: isNew && !isMine,
            label: isMine ? l10n.chatYou : l10n.planTitle,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: isMine
                    ? colors.primaryContainer
                    : colors.surfaceContainer,
                borderRadius: Radii.lg,
              ),
              child: Padding(
                padding: const EdgeInsets.all(Spacing.md),
                // The language of a message can differ from the app's.
                child: Text(
                  text,
                  textDirection: Bidi.detectRtlDirectionality(text)
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  style: TextStyle(
                    color: isMine
                        ? colors.onPrimaryContainer
                        : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      spacing: Spacing.sm,
      children: [
        const SizedBox.square(
          dimension: Spacing.md,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        Expanded(child: Text(AppLocalizations.of(context).chatThinking)),
      ],
    ),
  );
}

/// The course as it is now.
class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.plan, required this.onReview});

  final CoursePlan plan;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(Spacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Spacing.sm,
          children: [
            Text(l10n.chatCourse, style: theme.textTheme.labelLarge),
            CourseText(
              plan.title,
              isArabic: plan.isArabic,
              style: theme.textTheme.titleMedium,
            ),
            if (plan.minutes case final minutes?)
              Tag(
                icon: Icons.timer_outlined,
                label: l10n.planTimeAbout(courseTimeText(minutes, l10n)),
              ),
            for (final section in plan.sections)
              ExpansionTile(
                title: CourseText(section.title, isArabic: plan.isArabic),
                subtitle: Text(l10n.courseLessons(section.lessons.length)),
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final lesson in section.lessons)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Spacing.sm),
                      child: CourseText(lesson.title, isArabic: plan.isArabic),
                    ),
                ],
              ),
            Text(
              plan.quizQuestions == 0
                  ? l10n.planQuizzesOff
                  : l10n.chatQuizzesLater,
              style: theme.textTheme.bodySmall,
            ),
            FilledButton(onPressed: onReview, child: Text(l10n.chatReview)),
          ],
        ),
      ),
    );
  }
}
