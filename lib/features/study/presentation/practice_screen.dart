import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/course_text.dart';
import '../../../core/widgets/form_page.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../quizzes/presentation/choice_card.dart';
import '../data/study_repository.dart';
import '../domain/study.dart';
import 'study_providers.dart';

/// Questions the user got wrong, one after the other. It changes no score.
class PracticeScreen extends ConsumerWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(practiceProvider);
    if (value.value case final mistakes? when mistakes.isNotEmpty) {
      return _Practice(mistakes: mistakes);
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.practiceTitle)),
      body: value.isLoading
          ? const Center(child: CircularProgressIndicator())
          : value.hasError
          ? ErrorView(
              error: value.error!,
              onRetry: () => ref.invalidate(practiceProvider),
            )
          : MessageView(
              icon: Icons.check_circle_outline,
              message: l10n.practiceEmpty,
            ),
    );
  }
}

class _Practice extends ConsumerStatefulWidget {
  const _Practice({required this.mistakes});

  final List<Mistake> mistakes;

  @override
  ConsumerState<_Practice> createState() => _PracticeState();
}

class _PracticeState extends ConsumerState<_Practice> with SubmitState {
  /// Kept while practising, so that nothing moves when a list loads again.
  late final _mistakes = widget.mistakes;
  var _index = 0;
  var _learned = 0;
  String? _choice;

  /// Whether the checked choice was right. Null before that.
  bool? _isRight;

  Future<void> _check() async {
    late final bool isRight;
    final done = await submit(
      () async => isRight = await ref
          .read(studyRepositoryProvider)
          .practise(_mistakes[_index].question.id, _choice!),
    );
    if (!done) return;
    setState(() {
      _isRight = isRight;
      if (isRight) _learned++;
    });
    ref
      ..invalidate(streakProvider)
      ..invalidate(mistakesProvider);
  }

  void _show({required int index}) => setState(() {
    _index = index;
    _choice = null;
    _isRight = null;
    failure = null;
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (_index == _mistakes.length) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.practiceTitle)),
        body: MessageView(
          icon: Icons.check_circle_outline,
          title: l10n.practiceDone,
          message: l10n.practiceLearned(_learned, _mistakes.length),
          actions: [
            FilledButton(
              onPressed: () => context.go(Routes.learning),
              child: Text(l10n.practiceClose),
            ),
          ],
        ),
      );
    }
    final mistake = _mistakes[_index];
    return FormPage(
      title: l10n.practiceTitle,
      children: [
        Text(l10n.practiceProgress(_index + 1, _mistakes.length)),
        CourseText(
          '${mistake.courseTitle}\n${mistake.lessonTitle}',
          isArabic: mistake.isArabic,
          style: theme.textTheme.bodySmall,
        ),
        CourseText(
          mistake.question.prompt,
          isArabic: mistake.isArabic,
          style: theme.textTheme.titleLarge,
        ),
        RadioGroup<String>(
          groupValue: _choice,
          onChanged: (value) => setState(() => _choice = value),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.sm,
            children: [
              for (final choice in mistake.question.choices)
                ChoiceCard(
                  choice: choice,
                  isArabic: mistake.isArabic,
                  isChosen: choice.id == _choice,
                  enabled: !busy && _isRight == null,
                ),
            ],
          ),
        ),
        if (_isRight case final isRight?)
          Semantics(
            liveRegion: true,
            child: Row(
              spacing: Spacing.sm,
              children: [
                Icon(
                  isRight ? Icons.check_circle : Icons.cancel_outlined,
                  color: isRight
                      ? theme.colorScheme.primary
                      : theme.colorScheme.error,
                ),
                Expanded(
                  child: Text(
                    isRight ? l10n.practiceRight : l10n.practiceWrong,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
        if (failure case final failure?) FailureText(failure),
        if (_isRight == null)
          BusyButton(
            label: l10n.practiceCheck,
            busy: busy,
            onPressed: _choice == null ? null : _check,
          )
        else
          FilledButton(
            onPressed: () => _show(index: _index + 1),
            child: Text(l10n.practiceNext),
          ),
        if (_isRight == false)
          OutlinedButton(
            onPressed: () => _show(index: _index),
            child: Text(l10n.practiceAgain),
          )
        else if (_isRight == null)
          TextButton(
            onPressed: busy ? null : () => _show(index: _index + 1),
            child: Text(l10n.practiceSkip),
          ),
      ],
    );
  }
}
