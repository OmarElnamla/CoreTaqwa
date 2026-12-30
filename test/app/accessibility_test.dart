import 'dart:io';

import 'package:coretaqwa/core/files/course_file.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/core/theme/intro_colors.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/courses/domain/course_intro.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/features/creator/domain/creator_application.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/creator/presentation/course_schedule_fields.dart';
import 'package:coretaqwa/features/feedback/domain/feedback.dart';
import 'package:coretaqwa/features/quizzes/domain/quiz.dart';
import 'package:coretaqwa/features/study/domain/study.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Flutter's own accessibility checks on the main screens: tap targets of at
/// least 48 dp, a name on everything that can be tapped, and text contrast.
void main() {
  setUpAll(() async {
    // Contrast is measured on real letters, not on the boxes of the test font.
    final font = FontLoader('IBMPlexSansArabic');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final file = File('assets/fonts/IBMPlexSansArabic-$weight.ttf');
      font.addFont(
        file.readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
    }
    await font.load();
  });

  /// [contrast] is off where Flutter cannot measure it: it mistakes the border
  /// and label of a text field, and very short words, for pale text.
  /// [tapSize] is off for the review page: its email can only be selected by a
  /// long press, which Flutter counts as a small button.
  Future<void> check(
    TestApp app,
    String screen, {
    bool contrast = true,
    bool tapSize = true,
  }) async {
    if (tapSize) {
      await expectLater(
        app.tester,
        meetsGuideline(androidTapTargetGuideline),
        reason: screen,
      );
    }
    await expectLater(
      app.tester,
      meetsGuideline(labeledTapTargetGuideline),
      reason: screen,
    );
    if (!contrast) return;
    await expectLater(
      app.tester,
      meetsGuideline(textContrastGuideline),
      reason: screen,
    );
  }

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testInBothLanguages('learners, ${theme.name}', (tester, language) async {
      final semantics = tester.ensureSemantics();
      final app = TestApp(tester, language, status: const NoSession());
      app.settings.values[SettingKey.themeMode] = theme.name;
      app.courses.courses.addAll(sampleCourses());
      app.quizzes.add('a1', sampleQuiz(isArabic: true), sampleQuizKey);
      await app.start(onboardingDone: false);
      await check(app, 'onboarding');
      await app.tap(app.l10n.commonNext);
      await app.tap(app.l10n.commonNext);
      await check(app, 'consent');
      await app.tap(app.l10n.onboardingConsent);
      await check(app, 'about');
      await app.back();
      await app.tap(app.l10n.onboardingStart);
      await check(app, 'home');
      await app.tap('أساسيات البرمجة');
      await check(app, 'course');
      await app.tap(app.l10n.courseStart);
      await check(app, 'lesson', contrast: false);
      await app.tap('لون');
      await check(app, 'quiz', contrast: false);
      await app.tap(app.l10n.commonNext);
      await app.tap('صحيح');
      await app.tap(app.l10n.quizSubmit);
      await check(app, 'quiz result');
      await app.back();
      await app.back();
      await app.tap(app.l10n.navLearning);
      await check(app, 'my learning');
      await app.tap(app.l10n.navCreate);
      await check(app, 'create as a guest');
      await app.tap(app.l10n.navProfile);
      // Away from a heading that the bottom bar cuts off.
      await app.tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -80),
      );
      await app.tester.pumpAndSettle();
      await check(app, 'profile of a guest');
      await app.tap(app.l10n.authLogIn);
      await check(app, 'log in', contrast: false);
      semantics.dispose();
    });

    testInBothLanguages('books, files and intro, ${theme.name}', (
      tester,
      language,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = TestApp(
        tester,
        language,
        status: const Registered('member-id', email: 'member@example.com'),
      );
      app.settings.values[SettingKey.themeMode] = theme.name;
      app.profiles.nicknames['member-id'] = 'boss';
      app.creator.approve('member-id');
      const file = CourseFile(
        id: 'file',
        title: 'Reader',
        isBook: true,
        path: 'c/f.pdf',
      );
      app.courses.courses.add(
        Course(
          id: 'intro',
          title: 'Course with an intro',
          description: '',
          isArabic: false,
          creatorId: 'creator',
          creatorNickname: 'badr',
          intro: const CourseIntro(
            color: IntroColor.clay,
            tagline: 'Short and clear',
            audience: 'Beginners',
            outcomes: ['One thing'],
          ),
          sections: [
            Section(
              title: 'Part',
              lessons: [
                Lesson(
                  id: 'book',
                  title: 'Late book',
                  videoId: null,
                  isBook: true,
                  files: const [file],
                  readingTime: (from: 60, to: 180),
                  dueAt: DateTime(2026),
                ),
              ],
            ),
          ],
        ),
      );
      final id = await app.creator.createCourse(
        const CourseDetails(title: 'Own course', isArabic: false),
      );
      await app.creator.addSection(id, 'Section');
      await app.start();
      await app.tap('Course with an intro');
      await check(app, 'course with an intro');
      await app.tap('Late book');
      await check(app, 'book');
      await app.back();
      await app.back();
      await app.tap(app.l10n.navCreate);
      await app.tap('Own course');
      await app.tap(app.l10n.bookAdd);
      await check(app, 'new book', contrast: false);
      await app.back();
      await app.tap(app.l10n.introTitle);
      await check(app, 'intro editor', contrast: false);
      semantics.dispose();
    });

    testInBothLanguages('creators and admins, ${theme.name}', (
      tester,
      language,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = TestApp(
        tester,
        language,
        status: const Registered('member-id', email: 'member@example.com'),
      );
      app.settings.values[SettingKey.themeMode] = theme.name;
      app.profiles.nicknames['member-id'] = 'boss';
      app.moderation.admin = true;
      final id = await app.creator.createCourse(
        const CourseDetails(title: 'Waiting course', isArabic: false),
      );
      await app.creator.addSection(id, 'Section');
      await app.creator.addLesson(
        app.creator.courses[id]!.sections.single.id,
        const LessonDetails(title: 'Lesson one', videoId: 'jNQXAC9IVRw'),
      );
      await app.start();
      await app.tap(app.l10n.navCreate);
      await check(app, 'my courses');
      await app.tap('Waiting course');
      await check(app, 'course editor');
      await app.tap('Lesson one');
      await check(app, 'lesson editor', contrast: false);
      await app.back();
      await app.back();
      await app.creator.submit(id);
      await app.tap(app.l10n.creatorNewCourse);
      await check(app, 'course form', contrast: false);
      app.plans.answer = const CoursePlan(
        title: 'Planned course',
        description: '',
        isArabic: false,
        sections: [
          PlanSection(
            title: 'First',
            lessons: [
              PlanLesson(
                title: 'One',
                videoId: 'jNQXAC9IVRw',
                youtubeTitle: 'One | Channel',
              ),
            ],
          ),
        ],
      );
      await app.tap(app.l10n.planEntry);
      await check(app, 'AI helper', contrast: false);
      await app.say('https://youtube.com/playlist?list=PLMnrQYtC5_9M');
      await check(app, 'answer of the AI helper', contrast: false);
      await app.tap(app.l10n.chatReview);
      await check(app, 'suggestion of the AI helper', contrast: false);
      await app.back();
      await app.back();
      await app.tap(app.l10n.unsavedDiscard);
      await app.tap(app.l10n.creatorLimited);
      await app.tap(app.l10n.creatorCloseAtTime);
      await app.tap(app.l10n.creatorOpenLater);
      // From the last three fields down, with nothing half scrolled out.
      await app.tester.ensureVisible(find.text(app.l10n.creatorOpenLater));
      await app.tester.pumpAndSettle();
      await app.tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, 60),
      );
      await app.tester.pumpAndSettle();
      expect(find.byType(DayAndTimeField), findsNWidgets(2));
      await check(app, 'end of the course form', contrast: false);
      // Without changes, Back does not ask.
      await app.tap(app.l10n.creatorOpenLater);
      await app.tap(app.l10n.creatorLimited);
      await app.back();
      await app.tap(app.l10n.navProfile);
      await check(app, 'profile');
      await app.tap(app.l10n.accountEdit);
      await check(app, 'edit account', contrast: false);
      await app.back();
      await app.tap(app.l10n.personMine);
      await check(app, 'own page');
      await app.back();
      await app.tap(app.l10n.feedbackTitle);
      await check(app, 'send feedback', contrast: false);
      await app.back();
      await app.feedback.send(FeedbackKind.idea, 'More colors');
      await app.tap(app.l10n.feedbackInbox);
      await check(app, 'feedback of users');
      await app.back();
      app.creator.decide('badr-id', ApplicationStatus.pending);
      await app.tap(app.l10n.applicationsTitle);
      await check(app, 'applications');
      await app.back();
      app.moderation.trusted.add('badr-id');
      app.profiles.nicknames['badr-id'] = 'badr_teacher';
      await app.tap(app.l10n.trustedTitle);
      await check(app, 'trusted accounts');
      await app.back();
      await app.tap(app.l10n.reviewQueue);
      await check(app, 'review queue');
      await app.tap('Waiting course');
      await check(app, 'review', tapSize: false);
      await app.back();
      await app.back();
      await app.tap(app.l10n.helpTitle);
      await app.tap(app.l10n.helpCodeQuestion);
      // Back to the top, with nothing half scrolled out.
      await app.tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, 300),
      );
      await app.tester.pumpAndSettle();
      await check(app, 'help');
      await app.type(app.l10n.helpQuestion, 'Where are courses?');
      await app.tap(app.l10n.helpAsk);
      await app.tester.ensureVisible(find.text(app.l10n.helpReport));
      await app.tester.pumpAndSettle();
      await check(
        app,
        'answer of the assistant',
        tapSize: false,
        contrast: false,
      );
      await app.back();
      await app.tap(app.l10n.deleteAccountTitle);
      await check(app, 'delete account', contrast: false);
      semantics.dispose();
    });

    testInBothLanguages('practice and notes, ${theme.name}', (
      tester,
      language,
    ) async {
      final semantics = tester.ensureSemantics();
      final app = TestApp(tester, language, status: const Guest('guest-id'));
      app.settings.values[SettingKey.themeMode] = theme.name;
      app.study.streak = (days: 5, isToday: true);
      app.study.mistakes.add(
        const Mistake(
          question: Question(
            id: 'q1',
            prompt: 'What comes first?',
            choices: [
              AnswerChoice(id: 'a', label: 'The first answer'),
              AnswerChoice(id: 'b', label: 'The second answer'),
            ],
          ),
          courseTitle: 'A course',
          lessonTitle: 'A lesson',
          isArabic: false,
        ),
      );
      app.study.right['q1'] = 'a';
      await app.study.saveNote('lesson-1', 'Remember this for later');
      await app.start();
      await app.tap(app.l10n.navLearning);
      await check(app, 'My Learning');
      await app.tap(app.l10n.practiceTitle);
      await app.tap('The second answer');
      await app.tap(app.l10n.practiceCheck);
      await check(app, 'practice');
      await app.back();
      await app.tap(app.l10n.notesTitle);
      await check(app, 'my notes');
      await app.back();
      await app.tap(app.l10n.navProfile);
      await app.tap(app.l10n.checkTitle);
      await check(app, 'check a certificate', contrast: false);
      semantics.dispose();
    });
  }
}
