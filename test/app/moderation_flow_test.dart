import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  Future<void> courseMenu(TestApp app, String action) async {
    await app.tester.tap(find.byTooltip(app.l10n.courseOptions));
    await app.tester.pumpAndSettle();
    await app.tap(action);
  }

  Future<TestApp> openAsAdmin(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('admin-id', email: 'admin@example.com'),
    );
    app.profiles.nicknames['admin-id'] = 'boss';
    app.moderation.admin = true;
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'Waiting course', isArabic: false),
    );
    await app.creator.addSection(id, 'Section');
    final section = app.creator.courses[id]!.sections.single.id;
    await app.creator.addLesson(
      section,
      const LessonDetails(title: 'Lesson one', videoId: 'jNQXAC9IVRw'),
    );
    await app.creator.saveQuiz(
      app.creator.courses[id]!.sections.single.lessons.single.id,
      const [
        QuestionDraft(
          type: QuestionType.multipleChoice,
          prompt: 'Which one?',
          choices: ['This', 'That'],
          correct: 1,
        ),
      ],
    );
    await app.creator.submit(id);
    await app.start();
    await app.tap(app.l10n.navProfile);
    return app;
  }

  ManagedCourse only(TestApp app) => app.creator.courses.values.single;

  testInBothLanguages('a guest reports a course once', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    await app.tap('أساسيات البرمجة');
    await courseMenu(app, app.l10n.reportCourse);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, app.l10n.reportSend),
          )
          .enabled,
      isFalse,
    );
    await app.tap(app.l10n.reportCopyright);
    await app.tap(app.l10n.reportSend);
    expect(find.text(app.l10n.reportSent), findsOneWidget);
    expect(app.moderation.reports.single.reason, ReportReason.copyright);
    expect(find.text('دورة للمبتدئين.'), findsOneWidget);

    // The message covers the button for a moment.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await courseMenu(app, app.l10n.reportCourse);
    await app.tap(app.l10n.reportSpam);
    await app.tap(app.l10n.reportSend);
    expect(find.text(app.l10n.reportAlready), findsOneWidget);
  });

  testInBothLanguages('blocking hides a creator until it is undone', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    await app.tap('أساسيات البرمجة');
    await courseMenu(app, app.l10n.blockConfirm);
    expect(find.text(app.l10n.blockTitle('badr')), findsOneWidget);
    await app.tap(app.l10n.blockConfirm);
    expect(find.text('أساسيات البرمجة'), findsNothing);
    expect(find.text('Flutter basics'), findsOneWidget);

    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.reviewQueue), findsNothing);
    await app.tap(app.l10n.blockedTitle);
    await app.tap(app.l10n.blockUndo);
    expect(find.text(app.l10n.blockedEmpty), findsOneWidget);
    await app.back();
    await app.tap(app.l10n.navHome);
    expect(find.text('أساسيات البرمجة'), findsOneWidget);
  });

  testInBothLanguages('creators cannot report or block themselves', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('badr-id', email: 'badr@example.com'),
    );
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    await app.tap('أساسيات البرمجة');
    expect(find.byTooltip(app.l10n.courseOptions), findsNothing);
  });

  testInBothLanguages('an admin reviews the content and approves', (
    tester,
    language,
  ) async {
    final app = await openAsAdmin(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.reviewQueue);
    await app.tap('Waiting course');
    expect(find.text('member-id@example.com'), findsOneWidget);
    await app.tap('Lesson one');
    expect(app.player.videoId, 'jNQXAC9IVRw');
    expect(find.text('Which one?'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(l10n.reviewCorrectChoice)),
      findsOneWidget,
    );
    await app.tap(l10n.reviewApprove);
    expect(only(app).status, CourseStatus.published);
    expect(find.text(l10n.reviewQueueEmpty), findsOneWidget);
  });

  testInBothLanguages('a rejection needs a reason', (tester, language) async {
    final app = await openAsAdmin(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.reviewQueue);
    await app.tap('Waiting course');
    await app.tap(l10n.reviewReject);
    await app.tap(l10n.reviewReject);
    expect(find.text(l10n.commonRequired), findsOneWidget);
    await app.type(l10n.reviewReason, 'Bad sound');
    await app.tap(l10n.reviewReject);
    expect(only(app).status, CourseStatus.rejected);
    expect(only(app).rejectionReason, 'Bad sound');
  });

  testInBothLanguages('an admin cannot approve a version they did not see', (
    tester,
    language,
  ) async {
    final app = await openAsAdmin(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.reviewQueue);
    await app.tap('Waiting course');
    final id = only(app).id;
    await app.creator.returnToDraft(id);
    await app.creator.updateCourse(
      id,
      const CourseDetails(title: 'Swapped course', isArabic: false),
    );
    await app.creator.submit(id);

    await app.tap(l10n.reviewApprove);
    expect(only(app).status, CourseStatus.pendingReview);
    expect(find.text(l10n.reviewChanged), findsOneWidget);
    expect(find.text('Swapped course'), findsOneWidget);
    await app.tap(l10n.reviewApprove);
    expect(only(app).status, CourseStatus.published);
  });

  testInBothLanguages('an admin handles reports', (tester, language) async {
    final app = await openAsAdmin(tester, language);
    final l10n = app.l10n;
    final id = only(app).id;
    app.creator.replace(id, status: CourseStatus.published);
    await app.moderation.report('other', ReportReason.spam, '');
    await app.moderation.report(id, ReportReason.copyright, 'Copied');
    await app.tap(l10n.reportsTitle);
    expect(find.text('Copied'), findsOneWidget);
    await tester.tap(find.text(l10n.reportDismiss).first);
    await tester.pumpAndSettle();
    expect(app.moderation.reports.single.courseId, id);

    await app.tap(l10n.reportOpenCourse);
    await app.tap(l10n.reviewRemove);
    await app.type(l10n.reviewReason, 'Copyright');
    await app.tap(l10n.reviewRemove);
    expect(only(app).rejectionReason, 'Copyright');
    expect(find.text(l10n.reportsEmpty), findsOneWidget);
  });

  testInBothLanguages('admin tools appear after starting offline', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('admin-id', email: 'admin@example.com'),
    );
    app.moderation
      ..admin = true
      ..nextFailure = const OfflineFailure();
    await app.start();
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.reviewQueue), findsNothing);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.reviewQueue), findsOneWidget);
  });

  testInBothLanguages('a reason is kept when sending fails', (
    tester,
    language,
  ) async {
    final app = await openAsAdmin(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.reviewQueue);
    await app.tap('Waiting course');
    await app.tap(l10n.reviewReject);
    await app.type(l10n.reviewReason, 'A long explanation');
    app.moderation.nextFailure = const OfflineFailure();
    await app.tap(l10n.reviewReject);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.reviewReject);
    await app.tap(l10n.reviewReject);
    expect(only(app).rejectionReason, 'A long explanation');
  });
}
