import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

PlanLesson _lesson(String title) =>
    PlanLesson(title: title, videoId: 'jNQXAC9IVRw', youtubeTitle: 'YT $title');

void main() {
  /// Scrolls [text] to the middle, so that the rows around it are visible too.
  Future<void> center(WidgetTester tester, String text) async {
    await Scrollable.ensureVisible(
      tester.element(find.text(text)),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
  }

  /// Holds [from], then drags it onto [to].
  Future<void> drag(WidgetTester tester, String from, String to) async {
    await center(tester, from);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(from)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final target = tester.getCenter(find.text(to).first);
    await gesture.moveTo(target - const Offset(0, 4));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  test('a lesson can be put anywhere in a plan', () {
    final plan = CoursePlan(
      title: 'T',
      description: '',
      isArabic: false,
      skipped: 0,
      sections: [
        PlanSection(
          title: 'A',
          lessons: [_lesson('1'), _lesson('2'), _lesson('3')],
        ),
        PlanSection(title: 'B', lessons: [_lesson('4')]),
      ],
    );
    String after(LessonPlace from, LessonPlace to) => plan
        .placed(from: from, to: to)
        .sections
        .map((s) => s.title + s.lessons.map((l) => l.title).join())
        .join(' ');
    const first = (section: 0, lesson: 0);
    const last = (section: 0, lesson: 2);
    expect(after(first, last), 'A231 B4');
    expect(after(last, first), 'A312 B4');
    expect(after(last, (section: 0, lesson: -1)), 'A312 B4');
    expect(after(first, (section: 1, lesson: 0)), 'A23 B41');
    expect(after(first, (section: 1, lesson: -1)), 'A23 B14');
    // A section without lessons cannot be saved.
    expect(after((section: 1, lesson: 0), first), 'A1423');
  });

  testInBothLanguages('sections and lessons of a course are dragged', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    await app.start();
    // Tall enough for both sections.
    tester.view.physicalSize =
        const Size(400, 1400) * tester.view.devicePixelRatio;
    final l10n = app.l10n;
    await app.tap(l10n.navCreate);
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', description: '', isArabic: false),
    );
    await app.creator.addSection(id, 'First');
    await app.creator.addSection(id, 'Second');
    List<ManagedSection> sections() => app.creator.courses[id]!.sections;
    final sectionId = sections().first.id;
    for (final title in ['One', 'Two', 'Three']) {
      await app.creator.addLesson(
        sectionId,
        LessonDetails(title: title, videoId: 'jNQXAC9IVRw'),
      );
    }
    List<String> lessons() => [
      for (final section in sections())
        for (final lesson in section.lessons) lesson.details.title,
    ];
    await app.refresh();
    await app.tap('My course');
    expect(find.text(l10n.creatorDragHelp), findsOneWidget);

    await drag(tester, 'One', 'Three');
    expect(lessons(), ['Two', 'Three', 'One']);
    await drag(tester, 'One', 'Two');
    expect(lessons(), ['One', 'Two', 'Three']);

    // Only the order changes, so another section does not take it.
    await drag(tester, 'One', 'Second');
    expect(sections().first.lessons, hasLength(3));

    await drag(tester, 'Second', 'First');
    expect(sections().map((s) => s.title), ['Second', 'First']);

    // After a failure the old order is back.
    app.creator.nextFailure = const OfflineFailure();
    await drag(tester, 'One', 'Three');
    expect(find.text(l10n.errorOffline), findsOneWidget);
    expect(lessons(), ['One', 'Two', 'Three']);
    expect(
      tester.getTopLeft(find.text('One')).dy,
      lessThan(tester.getTopLeft(find.text('Three')).dy),
    );

    // A short tap still opens the lesson.
    await app.tap('Two');
    expect(find.text(l10n.creatorEditQuiz), findsOneWidget);
  });

  testInBothLanguages('a lesson of a suggestion goes to another section', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    app.plans.answer = CoursePlan(
      title: 'Title',
      description: 'D',
      isArabic: false,
      skipped: 0,
      sections: [
        PlanSection(
          title: 'First',
          lessons: [for (var i = 1; i <= 12; i++) _lesson('L$i')],
        ),
        PlanSection(title: 'Second', lessons: [_lesson('Last')]),
      ],
    );
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navCreate);
    await app.tap(l10n.creatorNewCourse);
    await app.tap(l10n.planEntry);
    await app.type(l10n.planLinks, 'https://youtu.be/jNQXAC9IVRw');
    await app.tap(l10n.planStart);

    // Held at the edge, the page scrolls until the other section appears.
    await tester.ensureVisible(find.text('L1'));
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('L1')),
    );
    await tester.pump(const Duration(milliseconds: 400));
    final page = tester.getRect(find.byType(SingleChildScrollView).last);
    for (var i = 0; i < 400; i++) {
      if (tester.getCenter(find.text('Last')).dy < page.bottom - 80) break;
      await gesture.moveTo(Offset(page.center.dx, page.bottom - 10 - i % 2));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final target = tester.getCenter(find.text('Last'));
    expect(target.dy, lessThan(page.bottom), reason: 'scrolled');
    await gesture.moveTo(target);
    // Nothing can be dropped while the page still scrolls.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveTo(target + const Offset(0, 1));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    await app.tap(l10n.planSave);
    final saved = app.plans.saved.single.sections;
    expect(saved.last.lessons.map((l) => l.title), ['Last', 'L1']);
    expect(saved.first.lessons, hasLength(11));
  });

  testInBothLanguages('questions are dragged by their number', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navCreate);
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', description: '', isArabic: false),
    );
    await app.creator.addSection(id, 'First');
    await app.creator.addLesson(
      app.creator.courses[id]!.sections.single.id,
      const LessonDetails(title: 'One', videoId: 'jNQXAC9IVRw'),
    );
    await app.refresh();
    await app.tap('My course');
    await app.tap('One');
    await app.tap(l10n.creatorEditQuiz);
    for (final prompt in ['Apple?', 'Banana?']) {
      await app.tap(l10n.creatorAddTyped);
      final field = find.widgetWithText(TextField, l10n.creatorQuestion).last;
      await tester.ensureVisible(field);
      await tester.enterText(field, prompt);
      await tester.pumpAndSettle();
    }
    await drag(
      tester,
      l10n.quizQuestionNumber(2, 2),
      l10n.quizQuestionNumber(1, 2),
    );
    await app.tap(l10n.commonSave);
    final quiz = app.creator.courses[id]!.sections.single.lessons.single.quiz;
    expect(quiz.map((question) => question.prompt), ['Banana?', 'Apple?']);
  });
}
