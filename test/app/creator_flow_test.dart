import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/lessons/presentation/lesson_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const link = 'https://www.youtube.com/watch?v=jNQXAC9IVRw';

void main() {
  Future<TestApp> open(
    WidgetTester tester,
    AppLanguage language, {
    String? nickname = 'member',
  }) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    if (nickname != null) app.profiles.nicknames['member-id'] = nickname;
    await app.start();
    await app.tap(app.l10n.navCreate);
    return app;
  }

  Future<void> menu(TestApp app, String name, String action) async {
    final button = find.byTooltip(app.l10n.creatorOptionsFor(name));
    await app.tester.ensureVisible(button);
    await app.tester.pumpAndSettle();
    await app.tester.tap(button);
    await app.tester.pumpAndSettle();
    await app.tester.tap(find.text(action).last);
    await app.tester.pumpAndSettle();
  }

  /// A course with one section and one lesson, ready to submit.
  Future<ManagedCourse> addCourse(TestApp app) async {
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', isArabic: false),
    );
    await app.creator.addSection(id, 'First section');
    await app.creator.addLesson(
      app.creator.courses[id]!.sections.single.id,
      const LessonDetails(title: 'First lesson', videoId: 'jNQXAC9IVRw'),
    );
    return app.creator.courses[id]!;
  }

  testInBothLanguages('a creator needs a nickname', (tester, language) async {
    final app = await open(tester, language, nickname: null);
    expect(find.text(app.l10n.creatorNeedsNickname), findsOneWidget);
    expect(find.text(app.l10n.creatorNewCourse), findsNothing);
  });

  testInBothLanguages('a course is built and submitted on a phone', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    expect(find.text(l10n.creatorEmpty), findsOneWidget);
    await app.tap(l10n.creatorNewCourse);
    await app.type(l10n.creatorTitle, 'ab');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorTitleTooShort), findsOneWidget);
    await app.tap(l10n.languageEnglish);
    await app.type(l10n.creatorTitle, 'My course');
    await app.tap(l10n.commonSave);
    expect(find.text('My course'), findsOneWidget);
    expect(find.text(l10n.statusDraft), findsOneWidget);

    // The server says what is missing.
    await app.tap(l10n.creatorSubmit);
    expect(find.text(l10n.creatorNoSections), findsOneWidget);
    await app.tap(l10n.creatorAddSection);
    await app.type(l10n.creatorTitle, 'Basics');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorNoSections), findsNothing);
    await app.tap(l10n.creatorSubmit);
    expect(find.text(l10n.creatorEmptySection), findsOneWidget);

    // A lesson with a preview.
    await app.tap(l10n.creatorAddLesson);
    await app.type(l10n.creatorTitle, 'Zoo');
    await app.type(l10n.creatorLink, 'https://vimeo.com/1');
    await tester.pumpAndSettle();
    expect(find.text(l10n.creatorLinkInvalid), findsOneWidget);
    await app.type(l10n.creatorLink, link);
    await tester.pumpAndSettle();
    expect(app.player.videoId, 'jNQXAC9IVRw');
    await app.tap(l10n.commonSave);
    expect(find.text('Zoo'), findsOneWidget);
    expect(find.text(l10n.creatorQuestionCount(0)), findsOneWidget);

    // A quiz with one question of each type.
    await app.tap('Zoo');
    await app.tap(l10n.creatorEditQuiz);
    await app.tap(l10n.creatorAddMultipleChoice);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorQuizIncomplete), findsOneWidget);
    expect(find.text(l10n.creatorQuestionNoPrompt), findsOneWidget);
    Future<void> fill(String label, String text) async {
      final field = find.widgetWithText(TextField, label).last;
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    await fill(l10n.creatorQuestion, 'Which animals?');
    await fill(l10n.creatorChoice(1), 'Lions');
    await fill(l10n.creatorChoice(2), 'Elephants');
    expect(find.text(l10n.creatorQuestionNoCorrect), findsOneWidget);
    await tester.ensureVisible(find.byType(Radio<int>).at(1));
    await tester.tap(find.byType(Radio<int>).at(1));
    await tester.pumpAndSettle();
    expect(find.text(l10n.creatorQuizIncomplete), findsNothing);

    await app.tap(l10n.creatorAddTrueFalse);
    await fill(l10n.creatorQuestion, 'It is a zoo.');
    // In the language of the course, not of the app.
    await app.tap('True');
    await app.tap(l10n.commonSave);

    final quiz =
        app.creator.courses.values.single.sections.single.lessons.single.quiz;
    expect(quiz.map((question) => question.correct), [1, 0]);
    expect(quiz.first.choices, ['Lions', 'Elephants']);
    await app.back();
    expect(find.text(l10n.creatorQuestionCount(2)), findsOneWidget);

    // Submitted courses are locked until they are withdrawn.
    await app.tap(l10n.creatorSubmit);
    expect(find.text(l10n.statusPending), findsOneWidget);
    expect(find.text(l10n.creatorAddSection), findsNothing);
    expect(find.text(l10n.creatorEditDetails), findsNothing);
    await app.tap(l10n.creatorWithdraw);
    expect(find.text(l10n.statusDraft), findsOneWidget);
    await app.back();
    expect(find.text('My course'), findsOneWidget);
  });

  testInBothLanguages('sections and lessons are ordered, renamed and deleted', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    final course = await addCourse(app);
    await app.creator.addSection(course.id, 'Second section');
    List<String> titles() => [
      for (final s in app.creator.courses[course.id]!.sections) s.title,
    ];
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    await app.tap('My course');

    await menu(app, 'First section', l10n.creatorMoveDown);
    expect(titles(), ['Second section', 'First section']);
    await menu(app, 'Second section', l10n.creatorRename);
    await app.type(l10n.creatorTitle, 'Renamed');
    await app.tap(l10n.commonSave);
    expect(titles(), ['Renamed', 'First section']);

    // Deleting content asks first.
    await menu(app, 'First lesson', l10n.commonDelete);
    await app.tap(l10n.commonCancel);
    expect(find.text('First lesson'), findsOneWidget);
    await menu(app, 'First lesson', l10n.commonDelete);
    await app.tap(l10n.commonDelete);
    expect(find.text('First lesson'), findsNothing);
    await menu(app, 'Renamed', l10n.commonDelete);
    expect(titles(), ['First section']);

    await app.tap(l10n.creatorDeleteCourse);
    await app.tap(l10n.commonDelete);
    expect(app.creator.courses, isEmpty);
    expect(find.text(l10n.creatorEmpty), findsOneWidget);
  });

  testInBothLanguages('Back warns about unsaved changes', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.creatorNewCourse);
    await app.back();
    expect(find.text(l10n.creatorEmpty), findsOneWidget, reason: 'no changes');

    await app.tap(l10n.creatorNewCourse);
    await app.type(l10n.creatorTitle, 'Half a course');
    await app.back();
    expect(find.text(l10n.unsavedTitle), findsOneWidget);
    await app.tap(l10n.commonCancel);
    expect(find.text('Half a course'), findsOneWidget);
    await app.back();
    await app.tap(l10n.unsavedDiscard);
    expect(find.text(l10n.creatorEmpty), findsOneWidget);
  });

  testInBothLanguages('a video that cannot be embedded is refused', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    final course = await addCourse(app);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    await app.tap('My course');
    await app.tap('First lesson');
    await app.type(l10n.creatorLink, 'https://youtu.be/aqz-KE-bpKQ');
    await tester.pumpAndSettle();
    app.player.fail(PlayerProblem.unavailable);
    await tester.pumpAndSettle();
    expect(find.text(l10n.lessonVideoUnavailable), findsOneWidget);
    await app.tap(l10n.commonSave);
    ManagedLesson saved() =>
        app.creator.courses[course.id]!.sections.single.lessons.single;
    expect(saved().details.videoId, 'jNQXAC9IVRw');

    // Another video works, and Arabic digits are understood.
    await app.type(l10n.creatorLink, 'https://youtu.be/yI-8QHpGIP4');
    await app.type(l10n.creatorPassMark, '٨٠');
    await tester.pumpAndSettle();
    app.creator.nextFailure = const OfflineFailure();
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.commonSave);
    expect(saved().details.videoId, 'yI-8QHpGIP4');
    expect(saved().details.passPercent, 80);
  });

  testInBothLanguages('editing a published course takes it off Home', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    final course = await addCourse(app);
    app.creator.replace(course.id, status: CourseStatus.published);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    await app.tap('My course');
    expect(find.text(l10n.creatorPublishedBody), findsOneWidget);
    await app.tap(l10n.creatorReopen);
    expect(find.text(l10n.creatorReopenBody), findsOneWidget);
    await app.tap(l10n.commonCancel);
    expect(app.creator.courses[course.id]!.status, CourseStatus.published);
    await app.tap(l10n.creatorReopen);
    await app.tap(l10n.creatorReopen);
    expect(find.text(l10n.statusDraft), findsOneWidget);
    expect(find.text(l10n.creatorSubmit), findsOneWidget);
  });

  testInBothLanguages('a saved lesson is not added twice when loading fails', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    final course = await addCourse(app);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    await app.tap('My course');
    await app.tap(l10n.creatorAddLesson);
    await app.type(l10n.creatorTitle, 'Second lesson');
    await app.type(l10n.creatorLink, link);
    await tester.pumpAndSettle();
    app.creator.nextFetchFailure = const OfflineFailure();
    await app.tap(l10n.commonSave);

    // Back in the editor, which says that the course could not be loaded.
    expect(find.text(l10n.creatorEditCourse), findsOneWidget);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.commonRetry);
    expect(find.text('Second lesson'), findsOneWidget);
    expect(
      app.creator.courses[course.id]!.sections.single.lessons,
      hasLength(2),
    );
  });

  testInBothLanguages('a section title is kept when saving fails', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    await addCourse(app);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    await app.tap('My course');
    await app.tap(l10n.creatorAddSection);
    await app.type(l10n.creatorTitle, 'Typed once');
    app.creator.nextFailure = const OfflineFailure();
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.creatorAddSection);
    await app.tap(l10n.commonSave);
    expect(find.text('Typed once'), findsOneWidget);
  });
}
