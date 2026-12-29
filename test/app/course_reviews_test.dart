import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/moderation/domain/moderation.dart';
import 'package:coretaqwa/features/reviews/domain/review.dart';
import 'package:coretaqwa/features/reviews/presentation/reviews_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  Course course({bool started = true}) => Course(
    id: 'c',
    title: 'Review course',
    description: '',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    sections: [
      Section(
        title: 'Section',
        lessons: [
          Lesson(
            id: 'l1',
            title: 'A video',
            videoId: 'video-1',
            progress: LessonProgress(isStarted: started),
          ),
        ],
      ),
    ],
  );

  TestApp member(WidgetTester tester, AppLanguage language) {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    return app;
  }

  Future<void> openCourse(TestApp app) async {
    await app.start();
    await app.tap('Review course');
    await app.tester.scrollUntilVisible(
      find.text(app.l10n.reviewsTitle),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await app.tester.pumpAndSettle();
  }

  testInBothLanguages('a learner writes, changes and deletes a review', (
    tester,
    language,
  ) async {
    final app = member(tester, language);
    app.courses.courses.add(course());
    await openCourse(app);
    final l10n = app.l10n;
    expect(find.text(l10n.reviewsEmpty), findsOneWidget);

    await app.tap(l10n.reviewWrite);
    // Saving needs stars first.
    final save = find.widgetWithText(FilledButton, l10n.commonSave);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.tap(find.byTooltip(l10n.reviewStars(4)));
    await tester.pump();
    await app.type(l10n.reviewBodyLabel, 'see http://spam.example');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.reviewInvalid), findsOneWidget);

    await app.type(l10n.reviewBodyLabel, 'Very clear lessons.');
    await app.tap(l10n.commonSave);
    expect(find.text('Very clear lessons.'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) => widget is Stars && widget.stars == 4),
      findsOneWidget,
    );
    expect(app.reviews.reviews['c']!.single.stars, 4);

    await app.tap(l10n.reviewEdit);
    await tester.tap(find.byTooltip(l10n.reviewStars(2)));
    await app.tap(l10n.commonSave);
    expect(app.reviews.reviews['c']!.single.stars, 2);

    await app.tap(l10n.reviewEdit);
    await app.tap(l10n.commonDelete);
    expect(find.text(l10n.reviewsEmpty), findsOneWidget);
    expect(find.text(l10n.reviewWrite), findsOneWidget);
  });

  testInBothLanguages('others can report a review, and the average shows', (
    tester,
    language,
  ) async {
    final app = member(tester, language);
    app.courses.courses.add(course(started: false));
    app.reviews.reviews['c'] = [
      const CourseReview(
        authorId: 'sara-id',
        nickname: 'sara',
        stars: 5,
        body: 'شرح ممتاز.',
      ),
    ];
    app.reviews.ratings['c'] = (4.5, 3);
    await openCourse(app);
    final l10n = app.l10n;

    // Not started yet, so no review of their own.
    expect(find.text(l10n.reviewWrite), findsNothing);
    final average = NumberFormat(
      '0.0',
      language.locale.toLanguageTag(),
    ).format(4.5);
    expect(find.text(l10n.reviewAverage(average, 3)), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('شرح ممتاز.')).textDirection,
      TextDirection.rtl,
    );

    await tester.tap(find.byTooltip(l10n.reviewOptions));
    await tester.pumpAndSettle();
    await app.tap(l10n.reviewReport);
    await app.tap(l10n.reviewReport);
    expect(app.reviews.reported, ['c/sara-id']);
    expect(find.text(l10n.reportSent), findsOneWidget);
  });

  testInBothLanguages('a guest is asked to create an account', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course());
    await openCourse(app);
    expect(find.text(app.l10n.reviewNeedsAccount), findsOneWidget);
    expect(find.text(app.l10n.reviewWrite), findsNothing);
  });

  testInBothLanguages('an admin removes a reported review', (
    tester,
    language,
  ) async {
    final app = member(tester, language);
    app.moderation.admin = true;
    app.moderation.reports.add(
      const Report(
        id: 'r1',
        courseId: 'c',
        courseTitle: 'Review course',
        isArabic: false,
        reason: ReportReason.review,
        details: '1/5\nRude words',
        reviewUserId: 'sara-id',
      ),
    );
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navProfile);
    await app.tap(l10n.reportsTitle);
    expect(find.text('1/5\nRude words'), findsOneWidget);
    await app.tap(l10n.reviewDelete);
    await app.tap(l10n.reviewDelete);
    expect(app.moderation.removedReviews, ['c/sara-id']);
    expect(find.text(l10n.reviewDeleted), findsOneWidget);
    expect(find.text('1/5\nRude words'), findsNothing);
  });
}
