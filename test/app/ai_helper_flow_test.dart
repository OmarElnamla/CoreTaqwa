import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/features/moderation/domain/moderation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const _playlist = 'https://youtube.com/playlist?list=PLMnrQYtC5_9M&si=ijf';

PlanLesson _lesson(String title) => PlanLesson(
  title: title,
  videoId: 'jNQXAC9IVRw',
  youtubeTitle: '$title | Channel',
);

void main() {
  Future<TestApp> openHelper(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    app.plans.answer = CoursePlan(
      title: 'Stories',
      description: 'About stories',
      isArabic: false,
      skipped: 2,
      sections: [
        PlanSection(title: 'First', lessons: [_lesson('One'), _lesson('Two')]),
        PlanSection(title: 'Second', lessons: [_lesson('Three')]),
      ],
    );
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap(app.l10n.creatorNewCourse);
    await app.tap(app.l10n.planEntry);
    return app;
  }

  Future<void> choose(TestApp app, String item, String action) async {
    final menu = find.byTooltip(app.l10n.creatorOptionsFor(item));
    await app.tester.ensureVisible(menu);
    await app.tester.pumpAndSettle();
    await app.tester.tap(menu);
    await app.tester.pumpAndSettle();
    await app.tester.tap(find.text(action).last);
    await app.tester.pumpAndSettle();
  }

  testInBothLanguages('links become a course that the creator checks', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    expect(find.text(l10n.planNotice), findsOneWidget);

    await app.tap(l10n.planStart);
    expect(find.text(l10n.planLinksInvalid), findsOneWidget);
    await app.type(l10n.planLinks, 'https://example.com $_playlist');
    await app.tap(l10n.planStart);
    expect(find.text(l10n.planUnreadable(1)), findsOneWidget);
    expect(app.plans.asked, isEmpty);

    await app.type(l10n.planLinks, _playlist);
    await app.type(l10n.planInstructions, 'Two sections, please');
    // The page is still scrolling to the field.
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(l10n.planStart));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.planStart));
    await tester.pump();
    expect(find.text(l10n.planWaiting), findsOneWidget);
    await tester.pumpAndSettle();
    expect(app.plans.asked.single.playlistIds, ['PLMnrQYtC5_9M']);
    expect(app.plans.askedInstructions.single, 'Two sections, please');

    expect(find.text(l10n.planReview), findsOneWidget);
    expect(find.text(l10n.planSkipped(2)), findsOneWidget);
    expect(find.text(l10n.planOnYouTube('One | Channel')), findsOneWidget);

    await app.type(l10n.creatorTitle, 'My stories');
    await choose(app, 'One', l10n.creatorMoveDown);
    await choose(app, 'One', l10n.planMoveTo);
    await app.tap('Second');
    await choose(app, 'Three', l10n.commonDelete);
    await choose(app, 'First', l10n.creatorRename);
    await tester.enterText(find.byType(TextFormField).last, 'Start');
    await app.tap(l10n.commonSave);

    await app.tap(l10n.planSave);
    final saved = app.plans.saved.single;
    expect(saved.title, 'My stories');
    expect(saved.isArabic, language == AppLanguage.arabic);
    expect(
      saved.asText,
      'My stories\nAbout stories\n# Start\n- Two\n# Second\n- One',
    );
    // The new course is open in the editor.
    expect(find.text(l10n.creatorEditCourse), findsOneWidget);
    expect(find.text('My stories'), findsOneWidget);
  });

  testInBothLanguages('a failure keeps the links and the suggestion', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    await app.type(l10n.planLinks, _playlist);
    app.plans.nextFailure = const ValidationFailure(ValidationReason.planLimit);
    await app.tap(l10n.planStart);
    expect(find.text(l10n.planLimit), findsOneWidget);
    expect(find.text(_playlist), findsOneWidget);

    await app.tap(l10n.planStart);
    expect(find.text(l10n.planLimit), findsNothing);
    app.plans.nextFailure = const OfflineFailure();
    await app.tap(l10n.planSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    expect(app.creator.courses, isEmpty);

    // Back asks first.
    await app.back();
    expect(find.text(l10n.unsavedTitle), findsOneWidget);
    await app.tap(l10n.commonCancel);
    await app.tap(l10n.planSave);
    expect(app.creator.courses, hasLength(1));
  });

  testInBothLanguages('a creator can report the suggestion or start again', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    await app.type(l10n.planLinks, _playlist);
    await app.tap(l10n.planStart);

    await app.tap(l10n.planReport);
    await tester.enterText(find.byType(TextFormField).last, 'It is wrong');
    await app.tap(l10n.reportSend);
    expect(app.plans.reports, ['It is wrong']);
    expect(find.text(l10n.reportSent), findsOneWidget);

    await app.tap(l10n.planAgain);
    expect(find.text(l10n.planAgainBody), findsOneWidget);
    await app.tap(l10n.planAgain);
    expect(find.text(l10n.planStart), findsOneWidget);
    expect(find.text(_playlist), findsOneWidget);
  });

  testInBothLanguages('without lessons there is nothing to save', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    await app.type(l10n.planLinks, _playlist);
    await app.tap(l10n.planStart);
    await choose(app, 'First', l10n.commonDelete);
    await choose(app, 'Second', l10n.commonDelete);
    await app.tap(l10n.planSave);
    expect(app.plans.saved, isEmpty);
  });

  testInBothLanguages('an admin sees a report about the AI helper', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.moderation
      ..admin = true
      ..reports.add(
        const Report(
          id: 'r',
          courseId: null,
          courseTitle: null,
          isArabic: false,
          reason: ReportReason.ai,
          details: 'It is wrong\n\nStories',
        ),
      );
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navProfile);
    await app.tap(l10n.reportsTitle);
    expect(find.text(l10n.planTitle), findsOneWidget);
    expect(find.text(l10n.reportOpenCourse), findsNothing);
    await app.tap(l10n.reportDismiss);
    expect(app.moderation.reports, isEmpty);
  });
}
