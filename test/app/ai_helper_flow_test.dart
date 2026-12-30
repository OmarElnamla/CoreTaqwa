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
  videoId: 'video-$title',
  youtubeTitle: '$title | Channel',
);

CoursePlan _plan(String title, List<String> lessons) => CoursePlan(
  title: title,
  description: '',
  isArabic: false,
  sections: [
    PlanSection(title: 'First', lessons: [...lessons.map(_lesson)]),
  ],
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
      minutes: 90,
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

  testInBothLanguages('a conversation becomes a course that is checked', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    expect(find.text(l10n.planNotice), findsOneWidget);
    expect(find.text(l10n.chatWelcome), findsOneWidget);
    expect(find.byTooltip(l10n.chatOptions), findsNothing);

    // An example only fills the field.
    await app.tap(l10n.chatExampleStart);
    expect(app.plans.asked, isEmpty);
    app.plans.answers.add(const ChatAnswer(reply: 'What is it about?'));
    await tester.tap(find.byTooltip(l10n.chatSend));
    await tester.pump();
    expect(find.text(l10n.chatThinking), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('What is it about?'), findsOneWidget);
    expect(find.text(l10n.chatReview), findsNothing);

    await app.say('https://example.com $_playlist');
    expect(find.text(l10n.planUnreadable(1)), findsOneWidget);
    expect(app.plans.asked, hasLength(1));

    await app.say('Stories for children $_playlist');
    expect(app.plans.asked.last.playlistIds, ['PLMnrQYtC5_9M']);
    expect(app.plans.askedMessages.last.map((message) => message.isMine), [
      true,
      false,
      true,
    ]);
    expect(find.textContaining('Here is your course'), findsOneWidget);
    expect(find.textContaining(l10n.planSkipped(2)), findsOneWidget);
    expect(find.text('Stories'), findsOneWidget);

    final time = l10n.timeHoursAndMinutes(
      l10n.timeHours(1),
      l10n.timeMinutes(30),
    );
    expect(find.text(l10n.planTimeAbout(time)), findsOneWidget);

    await app.tap(l10n.chatReview);
    expect(find.text(l10n.planReview), findsOneWidget);
    // The time comes from the videos, and the creator can change it.
    expect(find.text(l10n.planTimeHelp), findsOneWidget);
    await app.type(l10n.creatorHours, '2');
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
    expect(saved.isArabic, isFalse);
    expect(
      saved.asText,
      'My stories\nAbout stories\n# Start\n- Two\n# Second\n- One',
    );
    // The new course is open in the editor.
    expect(find.text(l10n.creatorEditCourse), findsOneWidget);
    expect(find.text('My stories'), findsOneWidget);
  });

  testInBothLanguages('the AI knows what the creator changed by hand', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    await app.say(_playlist);
    await app.tap(l10n.chatReview);
    await app.type(l10n.creatorTitle, 'My stories');
    await choose(app, 'Three', l10n.commonDelete);
    await app.back();
    expect(find.text('My stories'), findsOneWidget);

    app.plans.answers.add(
      ChatAnswer(
        reply: 'Which one is new?',
        plan: _plan('My stories', ['One', 'Two']),
        leftOutIds: const ['video-Three'],
        newIds: const ['jNQXAC9IVRw'],
      ),
    );
    await app.say('And https://youtu.be/jNQXAC9IVRw');
    expect(app.plans.askedPlans.last!.title, 'My stories');
    expect(app.plans.askedPlans.last!.lessons, hasLength(2));
    expect(app.plans.askedLeftOut.last, ['video-Three']);
    expect(app.plans.asked.last.videoIds, ['jNQXAC9IVRw']);

    // A video that the AI has not used yet is sent again.
    app.plans.answers.add(
      ChatAnswer(reply: 'Done', plan: _plan('New title', ['Two'])),
    );
    await app.say('The last one');
    expect(app.plans.asked.last.videoIds, ['jNQXAC9IVRw']);
    expect(app.plans.askedLeftOut.last, ['video-Three']);
    expect(find.text('New title'), findsOneWidget);
    expect(find.text('My stories'), findsNothing);
  });

  testInBothLanguages('the answer is in view above a long course', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    app.plans.answers.add(
      ChatAnswer(
        reply: 'Twelve sections',
        plan: CoursePlan(
          title: 'Long',
          description: '',
          isArabic: false,
          sections: [
            for (var i = 0; i < 12; i++)
              PlanSection(title: 'Section $i', lessons: [_lesson('$i')]),
          ],
        ),
      ),
    );
    await app.say(_playlist);
    expect(find.text('Twelve sections').hitTestable(), findsOneWidget);
    expect(find.text(app.l10n.chatReview).hitTestable(), findsNothing);
  });

  testInBothLanguages('a failure keeps the message and the course', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    app.plans.nextFailure = const ValidationFailure(ValidationReason.planLimit);
    await app.say(_playlist);
    expect(find.text(l10n.planLimit), findsOneWidget);
    // Only in the field, ready to be sent again.
    expect(find.text(_playlist), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.chatSend));
    await tester.pumpAndSettle();
    expect(find.text(l10n.planLimit), findsNothing);
    expect(app.plans.askedMessages.last, hasLength(1));

    await app.tap(l10n.chatReview);
    app.plans.nextFailure = const OfflineFailure();
    await app.tap(l10n.planSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    expect(app.creator.courses, isEmpty);

    // Back goes to the chat, and from there it asks first.
    await app.back();
    expect(find.text(l10n.errorOffline), findsNothing);
    await app.back();
    expect(find.text(l10n.unsavedTitle), findsOneWidget);
    await app.tap(l10n.commonCancel);
    await app.tap(l10n.chatReview);
    await app.tap(l10n.planSave);
    expect(app.creator.courses, hasLength(1));
  });

  testInBothLanguages('a creator can report an answer or start again', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    Future<void> option(String text) async {
      await tester.tap(find.byTooltip(l10n.chatOptions));
      await tester.pumpAndSettle();
      await app.tap(text);
    }

    app.plans.answers.add(const ChatAnswer(reply: 'A bad answer'));
    await app.say('Hello');
    await option(l10n.planReport);
    await tester.enterText(find.byType(TextFormField).last, 'It is wrong');
    await app.tap(l10n.reportSend);
    expect(app.plans.reports, ['It is wrong | A bad answer']);
    expect(find.text(l10n.reportSent), findsOneWidget);

    await option(l10n.planAgain);
    expect(find.text(l10n.planAgainBody), findsOneWidget);
    await app.tap(l10n.planAgain);
    expect(find.text('A bad answer'), findsNothing);
    expect(find.text(l10n.chatExampleStart), findsOneWidget);
  });

  testInBothLanguages('without lessons there is nothing to save', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    await app.say(_playlist);
    await app.tap(l10n.chatReview);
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

  testInBothLanguages('the last change can be taken back', (
    tester,
    language,
  ) async {
    final app = await openHelper(tester, language);
    final l10n = app.l10n;
    expect(find.text(l10n.chatUndo), findsNothing);
    await app.say('Make a course $_playlist');
    app.plans.answers.add(
      ChatAnswer(reply: 'Changed', plan: _plan('Other title', ['One'])),
    );
    await app.say('Change everything');
    expect(find.text('Other title'), findsOneWidget);

    await app.tap(l10n.chatUndo);
    expect(find.text('Stories'), findsOneWidget);
    expect(find.text('Other title'), findsNothing);
    expect(find.text('Changed'), findsNothing);
    // The message can be written differently.
    expect(find.text('Change everything'), findsOneWidget);

    await app.tap(l10n.chatUndo);
    expect(find.text('Stories'), findsNothing);
    expect(find.text(l10n.chatUndo), findsNothing);
  });
}
