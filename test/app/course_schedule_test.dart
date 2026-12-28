import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/widgets/closing_tag.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/creator/presentation/course_schedule_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

/// Courses that open and close at a chosen day and time.
void main() {
  Course course({DateTime? opensAt, DateTime? closesAt}) => Course(
    id: 'c',
    title: 'Evening course',
    description: 'What it is about',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    opensAt: opensAt,
    closesAt: closesAt,
    sections: [
      Section(
        title: 'First evening',
        lessons: [
          if (opensAt == null)
            const Lesson(id: 'l1', title: 'A video', videoId: 'video-1'),
        ],
      ),
    ],
  );

  String text(WidgetTester tester, DateTime time) =>
      dayAndTime(time, tester.element(find.byType(Scaffold).last));

  testInBothLanguages('lessons stay locked until the course opens', (
    tester,
    language,
  ) async {
    final opensAt = DateTime.now().add(const Duration(days: 2));
    final closesAt = opensAt.add(const Duration(days: 7));
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course(opensAt: opensAt, closesAt: closesAt));
    await app.start();
    final l10n = app.l10n;
    final opens = l10n.courseOpensAt(text(tester, opensAt));
    expect(opens, contains(' ${opensAt.day}'));
    expect(opens, isNot(contains(RegExp('[٠-٩]'))));
    expect(find.text(opens), findsOneWidget);
    expect(find.byType(ClosingTag), findsNothing);

    await app.tap('Evening course');
    expect(find.text(opens), findsOneWidget);
    expect(
      find.text(l10n.courseClosesAt(text(tester, closesAt))),
      findsOneWidget,
    );
    expect(find.text('What it is about'), findsOneWidget);
    expect(find.text(l10n.courseLocked(text(tester, opensAt))), findsOneWidget);
    expect(find.text('First evening'), findsOneWidget);
    expect(find.text(l10n.courseStart), findsNothing);

    // The page opens the lessons by itself when the time comes.
    app.courses.courses
      ..removeWhere((course) => course.id == 'c')
      ..add(course(closesAt: closesAt));
    await tester.pump(const Duration(days: 2, seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('A video'), findsOneWidget);
    expect(find.text(l10n.courseStart), findsOneWidget);
    expect(find.text(opens), findsNothing);
  });

  Future<TestApp> creator(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    app.creator.courses['mine'] = const ManagedCourse(
      id: 'mine',
      creatorId: 'member-id',
      creatorNickname: 'member',
      details: CourseDetails(title: 'My course', isArabic: false),
      status: CourseStatus.draft,
      rejectionReason: null,
      submittedAt: null,
      sections: [
        ManagedSection(
          id: 's',
          title: 'Section',
          lessons: [
            ManagedLesson(
              id: 'l',
              details: LessonDetails(title: 'Lesson', videoId: 'jNQXAC9IVRw'),
              quiz: [],
            ),
          ],
        ),
      ],
    );
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    return app;
  }

  ManagedCourse mine(TestApp app) => app.creator.courses['mine']!;

  /// Changes [current] to the 15th of the next month and keeps the time.
  Future<DateTime> chooseNextMonth(
    TestApp app,
    String label,
    DateTime current,
  ) async {
    final tester = app.tester;
    await app.tap(label);
    final material = MaterialLocalizations.of(
      tester.element(find.byType(DatePickerDialog)),
    );
    await tester.tap(find.byTooltip(material.nextMonthTooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(material.formatDecimal(15)));
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text(material.okButtonLabel));
    await tester.pumpAndSettle();
    return DateTime(current.year, current.month + 1, 15, current.hour);
  }

  testInBothLanguages('a creator chooses when a course opens and closes', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    final now = DateTime.now();
    await app.tap(l10n.creatorEditDetails);
    await app.tap(l10n.creatorOpenLater);
    expect(find.text(text(tester, eveningAfter(now, 1))), findsOneWidget);
    await app.tap(l10n.creatorLimited);
    await app.tap(l10n.creatorCloseAtTime);
    expect(find.text(text(tester, eveningAfter(now, 8))), findsOneWidget);

    // Opening after closing is refused.
    await chooseNextMonth(app, l10n.creatorOpensAt, eveningAfter(now, 1));
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorCloseBeforeOpening), findsOneWidget);
    await app.tap(l10n.creatorOpenLater);
    final closesAt = await chooseNextMonth(
      app,
      l10n.creatorClosesAt,
      eveningAfter(now, 8),
    );
    await app.tap(l10n.creatorOpenLater);
    await app.tap(l10n.commonSave);
    expect(mine(app).details.opensAt, eveningAfter(now, 1));
    expect(mine(app).details.closesAt, closesAt);
    expect(mine(app).details.openDays, isNull);
    expect(find.byType(OpeningTag), findsOneWidget);
    expect(find.byType(ClosingTimeTag), findsOneWidget);

    // Both can be removed again.
    await app.tap(l10n.creatorEditDetails);
    await app.tap(l10n.creatorOpenLater);
    await app.tap(l10n.creatorLimited);
    await app.tap(l10n.commonSave);
    expect(mine(app).details.opensAt, isNull);
    expect(mine(app).details.closesAt, isNull);
  });

  testInBothLanguages('a closing time that has passed is explained', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    app.creator.replace(
      'mine',
      details: CourseDetails(
        title: 'My course',
        isArabic: false,
        closesAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    );
    await app.tap(l10n.creatorSubmit);
    expect(find.text(l10n.creatorClosingPassed), findsOneWidget);
    expect(mine(app).status, CourseStatus.draft);
    await app.back();
    await app.tap('My course');
    await app.tap(l10n.creatorEditDetails);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorCloseInPast), findsOneWidget);
  });

  testInBothLanguages('a creator sees that a published course opens later', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    app.creator.replace(
      'mine',
      status: CourseStatus.published,
      details: CourseDetails(
        title: 'My course',
        isArabic: false,
        opensAt: DateTime.now().add(const Duration(days: 2)),
      ),
    );
    await app.back();
    await app.refresh();
    expect(find.byType(OpeningTag), findsOneWidget);
    await app.tap('My course');
    expect(find.text(l10n.creatorUpcomingBody), findsOneWidget);
  });

  testInBothLanguages('a closed course opens again until a chosen time', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.back();
    app.creator.replace(
      'mine',
      status: CourseStatus.published,
      closesAt: DateTime.now().subtract(const Duration(days: 1)),
    );
    await app.refresh();
    await app.tap('My course');
    await app.tap(l10n.creatorOpenAgain);
    await app.tap(l10n.creatorCloseAtTime);
    await app.tap(l10n.creatorOpenAgain);
    expect(mine(app).closesAt, eveningAfter(DateTime.now(), 7));
    expect(mine(app).isClosed, isFalse);
  });
}
