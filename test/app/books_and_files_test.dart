import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/files/course_file.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/theme/intro_colors.dart';
import 'package:coretaqwa/core/widgets/youtube_logo.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/courses/domain/course_intro.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const driveId = '1AbCdEfGhIjKlMnOpQrStUvWxYz_-012345';
const driveLink = 'https://drive.google.com/file/d/$driveId/view';

Course courseWith(List<Lesson> lessons, {CourseIntro? intro}) => Course(
  id: 'books',
  title: 'Course with books',
  description: '',
  isArabic: false,
  creatorId: 'creator',
  creatorNickname: 'badr',
  intro: intro,
  sections: [Section(title: 'Part one', lessons: lessons)],
);

const book = Lesson(
  id: 'book',
  title: 'My book',
  videoId: null,
  isBook: true,
  files: [
    CourseFile(id: 'f', title: 'My book', isBook: true, driveId: driveId),
  ],
);

void main() {
  Future<TestApp> learner(
    WidgetTester tester,
    AppLanguage language,
    Course course,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course);
    await app.start();
    if (find.text(course.title).evaluate().isEmpty) {
      await app.scrollTo(course.title);
    }
    await app.tap(course.title);
    return app;
  }

  Future<TestApp> creator(WidgetTester tester, AppLanguage language) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', isArabic: false),
    );
    await app.creator.addSection(id, 'First section');
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    return app;
  }

  testInBothLanguages('a book remembers the pages and the place', (
    tester,
    language,
  ) async {
    final app = await learner(tester, language, courseWith([book]));
    final l10n = app.l10n;
    await app.tap('My book');
    await app.tap(l10n.bookOpen);
    for (var page = 1; page <= 4; page++) {
      app.book.turnTo(page);
      await tester.pump(const Duration(seconds: 3));
    }
    // Leafing through does not count.
    app.book.turnTo(5);
    await tester.pump(const Duration(seconds: 1));
    app.book.turnTo(6);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(l10n.bookPage(6, 10)), findsOneWidget);
    await app.back();
    expect(app.progress.pages['book'], {1, 2, 3, 4});
    expect(find.text(l10n.bookPagesRead(4, 10)), findsOneWidget);

    await app.tap(l10n.bookContinue(6));
    expect(app.book.firstPage, 6);
    for (var page = 6; page <= 10; page++) {
      app.book.turnTo(page);
      await tester.pump(const Duration(seconds: 3));
    }
    await app.back();
    expect(find.text(l10n.bookPagesRead(9, 10)), findsOneWidget);
    expect(find.text(l10n.lessonCompleted), findsOneWidget);
    await app.back();
    expect(find.text(l10n.bookPagesRead(9, 10)), findsOneWidget);
  });

  testInBothLanguages('pages are sent again after a lost connection', (
    tester,
    language,
  ) async {
    final app = await learner(tester, language, courseWith([book]));
    await app.tap('My book');
    app.progress.failures.add(const OfflineFailure());
    await app.tap(app.l10n.bookOpen);
    app.book.turnTo(1);
    await tester.pump(const Duration(seconds: 3));
    await app.back();
    expect(find.text(app.l10n.lessonNotSaved), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.lessonNotSaved), findsNothing);
    expect(app.progress.pages['book'], {1});
  });

  testInBothLanguages('a book that cannot be shown opens in Google Drive', (
    tester,
    language,
  ) async {
    final app = await learner(tester, language, courseWith([book]));
    await app.tap('My book');
    app.files.bookFailure = const ValidationFailure(
      ValidationReason.bookUnreadable,
    );
    await app.tap(app.l10n.bookOpen);
    expect(find.text(app.l10n.bookUnreadable), findsOneWidget);
    await app.tap(app.l10n.fileOpenDrive);
    expect('${app.openedLinks.single}', contains(driveId));
    app.files.bookFailure = null;
    await app.tap(app.l10n.commonRetry);
    app.book.turnTo(2);
    await tester.pumpAndSettle();
    expect(find.text(app.l10n.bookPage(2, 10)), findsOneWidget);
    await app.back();
  });

  testInBothLanguages('finish days show as open or late', (
    tester,
    language,
  ) async {
    final now = DateTime.now();
    final app = await learner(
      tester,
      language,
      courseWith([
        Lesson(
          id: 'late',
          title: 'Late lesson',
          videoId: 'jNQXAC9IVRw',
          dueAt: now.subtract(const Duration(days: 1)),
        ),
        Lesson(
          id: 'soon',
          title: 'Soon lesson',
          videoId: 'jNQXAC9IVRw',
          dueAt: now.add(const Duration(days: 1)),
        ),
        Lesson(
          id: 'done',
          title: 'Done lesson',
          videoId: 'jNQXAC9IVRw',
          dueAt: now.subtract(const Duration(days: 1)),
          progress: const LessonProgress(isStarted: true, isCompleted: true),
        ),
      ]),
    );
    await tester.ensureVisible(find.text('Done lesson'));
    expect(find.byIcon(Icons.event_busy_outlined), findsOneWidget);
    expect(find.byIcon(Icons.event_outlined), findsOneWidget);
    // Late, but still open.
    await app.tap('Late lesson');
    expect(find.byIcon(Icons.event_busy_outlined), findsOneWidget);
    app.player.play(0, 1);
    await tester.pumpAndSettle();
  });

  testInBothLanguages('recordings can be downloaded', (tester, language) async {
    final app = await learner(
      tester,
      language,
      courseWith(const [
        Lesson(
          id: 'video',
          title: 'A video',
          videoId: 'jNQXAC9IVRw',
          files: [
            CourseFile(id: 'a', title: 'Audio', isBook: false, path: 'c/a.mp3'),
            CourseFile(id: 'b', title: 'Film', isBook: false, driveId: driveId),
          ],
        ),
      ]),
    );
    await app.tap('A video');
    await app.tap('Audio');
    await app.tap('Film');
    expect(
      [for (final link in app.openedLinks) link.host],
      ['files.example', 'drive.google.com'],
    );
    app.files.nextFailure = const OfflineFailure();
    await app.tap('Audio');
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
  });

  testInBothLanguages('the intro page shows its words', (
    tester,
    language,
  ) async {
    final app = await learner(
      tester,
      language,
      courseWith(
        [book],
        intro: const CourseIntro(
          color: IntroColor.plum,
          tagline: 'Learn it well',
          audience: 'Beginners',
          outcomes: ['First thing', 'Second thing'],
          coverPath: 'books/cover.png',
        ),
      ),
    );
    for (final text in [
      'Learn it well',
      app.l10n.introOutcomes,
      'Second thing',
      app.l10n.introAudience,
      'Beginners',
    ]) {
      await tester.ensureVisible(find.text(text));
      expect(find.text(text), findsOneWidget);
    }
  });

  testInBothLanguages('a creator adds a book from the phone', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.bookAdd);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.fileMissing), findsOneWidget);
    expect(find.text(l10n.fileRightsMissing), findsOneWidget);
    app.chosenFile = const ChosenFile(name: 'Fiqh.pdf', path: 'x', bytes: 9);
    await app.tap(l10n.fileChoose);
    expect(find.text('Fiqh.pdf'), findsOneWidget);
    await app.tap(l10n.fileRights);

    // The reading time is needed, and goes from less to more.
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.bookTimeInvalid(100)), findsOneWidget);
    await app.type(l10n.bookTimeFrom, '٣');
    await app.type(l10n.bookTimeTo, '1');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.bookTimeToInvalid), findsOneWidget);
    await app.type(l10n.bookTimeFrom, '1');
    await app.type(l10n.bookTimeTo, '3');

    // A failed upload leaves no empty book behind.
    app.files.nextFailure = const ValidationFailure(
      ValidationReason.fileRefused,
    );
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.fileRefused), findsOneWidget);
    expect(app.creator.courses.values.single.sections.single.lessons, isEmpty);

    await app.tap(l10n.commonSave);
    final lesson =
        app.creator.courses.values.single.sections.single.lessons.single;
    expect(lesson.details.isBook, isTrue);
    expect(lesson.details.title, 'Fiqh');
    expect(lesson.details.readingTime, (from: 60, to: 180));
    expect(app.files.uploaded[lesson.book!.path], 'Fiqh.pdf');
    expect(find.text('Fiqh'), findsOneWidget);
  });

  testInBothLanguages('a creator replaces a book and sets a day', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.bookAdd);
    await app.tap(l10n.fileFromDrive);
    await app.type(l10n.fileDriveLink, 'https://example.com');
    await app.type(l10n.creatorTitle, 'Seerah');
    await app.tap(l10n.fileRights);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.fileDriveInvalid), findsOneWidget);
    await app.type(l10n.fileDriveLink, driveLink);
    await app.tap(l10n.creatorMinutes);
    await app.type(l10n.bookTimeFrom, '20');
    await app.type(l10n.bookTimeTo, '45');
    await app.tap(l10n.commonSave);

    ManagedLesson lesson() =>
        app.creator.courses.values.single.sections.single.lessons.single;
    expect(lesson().book!.driveId, driveId);
    expect(lesson().details.readingTime, (from: 20, to: 45));

    await app.tap('Seerah');
    await app.tap(l10n.bookReplace);
    app.chosenFile = const ChosenFile(name: 'New.pdf', path: 'x', bytes: 9);
    await app.tap(l10n.fileChoose);
    await app.tap(l10n.fileRights);
    await app.tap(l10n.dueSwitch);
    await app.tap(l10n.commonSave);
    expect(lesson().files, hasLength(1));
    expect(lesson().book!.path, isNotNull);
    expect(lesson().details.title, 'Seerah');
    expect(lesson().details.dueAt!.isAfter(DateTime.now()), isTrue);
  });

  testInBothLanguages('a creator adds and deletes a recording', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.creator.addLesson(
      app.creator.courses.values.single.sections.single.id,
      const LessonDetails(title: 'A video', videoId: 'jNQXAC9IVRw'),
    );
    await app.back();
    await app.tap('My course');
    await app.tap('A video');
    await app.tap(l10n.creatorAudioFile);
    app.chosenFile = const ChosenFile(name: 'talk.mp3', path: 'x', bytes: 9);
    await app.tap(l10n.fileChoose);
    await app.tap(l10n.fileRights);
    await app.tap(l10n.commonSave);

    ManagedLesson lesson() =>
        app.creator.courses.values.single.sections.single.lessons.single;
    expect(lesson().recordings.single.title, 'talk');
    expect(lesson().recordings.single.isAudio, isTrue);
    expect(lesson().details.isMedia, isFalse);
    await app.tap('A video');
    final delete = find.byTooltip(l10n.recordingDelete('talk'));
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await app.tap(l10n.commonDelete);
    expect(lesson().recordings, isEmpty);
  });

  testInBothLanguages('a lesson with a video and a sound, without YouTube', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.creatorAddLesson);
    await app.type(l10n.creatorTitle, 'Own files');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.creatorSourceMissing), findsOneWidget);

    await app.tap(l10n.creatorVideoFile);
    // Videos are never uploaded.
    expect(find.text(l10n.creatorVideoDriveHelp), findsOneWidget);
    expect(find.text(l10n.fileFromPhone), findsNothing);
    expect(find.text(l10n.fileChoose), findsNothing);
    await app.type(l10n.fileDriveLink, driveLink);
    await app.tap(l10n.fileRights);
    await app.tap(l10n.creatorAudioFile);
    app.chosenFile = const ChosenFile(name: 'talk.mp3', path: 'x', bytes: 9);
    await app.tap(l10n.fileChoose);
    await app.tester.ensureVisible(find.text(l10n.fileRights).last);
    await app.tester.tap(find.text(l10n.fileRights).last);
    await app.tester.pumpAndSettle();

    // The lesson is saved, but its files are not. Trying again makes no copy.
    app.files.nextFailure = const OfflineFailure();
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.commonSave);
    final lesson =
        app.creator.courses.values.single.sections.single.lessons.single;
    expect(lesson.isQuiz, isFalse);
    expect(lesson.details.isMedia, isTrue);
    expect(
      [for (final file in lesson.recordings) file.title],
      ['Own files', 'talk'],
    );
    expect([for (final file in lesson.recordings) file.isAudio], [false, true]);
  });

  testInBothLanguages('a learner chooses between video and sound', (
    tester,
    language,
  ) async {
    final app = await learner(
      tester,
      language,
      courseWith(const [
        Lesson(
          id: 'mixed',
          title: 'Mixed lesson',
          videoId: 'jNQXAC9IVRw',
          files: [
            CourseFile(
              id: 'a',
              title: 'Sound',
              isBook: false,
              isAudio: true,
              path: 'c/a.mp3',
            ),
          ],
        ),
        Lesson(
          id: 'own',
          title: 'Own lesson',
          videoId: null,
          isMedia: true,
          files: [
            CourseFile(id: 'b', title: 'Film', isBook: false, path: 'c/b.mp4'),
          ],
        ),
      ]),
    );
    final l10n = app.l10n;
    await app.tap('Mixed lesson');
    expect(app.player.isAudio, isNull);
    expect(find.byType(YouTubeLogo), findsOneWidget);
    await app.tap(l10n.sourceAudio);
    expect(app.player.isAudio, isTrue);
    expect(find.byType(YouTubeLogo), findsNothing);
    expect(find.text(l10n.mediaRule), findsOneWidget);
    await app.tap(l10n.sourceYouTube);
    expect(app.player.isAudio, isNull);

    await app.back();
    await app.tap('Own lesson');
    expect(app.player.isAudio, isFalse);
    expect(find.text(l10n.sourceVideo), findsNothing);
    app.player.play(0, 10);
    await tester.pumpAndSettle();
    expect(app.progress.saved.keys, contains('own'));
  });

  testInBothLanguages('a creator makes an intro page', (
    tester,
    language,
  ) async {
    final app = await creator(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.introTitle);
    await app.tap(l10n.introColorOlive);
    await app.tap(l10n.introColorOwn);
    await app.type(l10n.colorPickerCode, '12ab9f');
    await app.tap(l10n.colorPickerUse);
    await app.tap(l10n.introCoverAdd);
    expect(app.crops, [CropShape.cover]);
    await app.type(l10n.introTagline, 'Short and clear');
    await app.type(l10n.introOutcomes, List.filled(7, 'a').join('\n'));
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.introOutcomesInvalid(6, 120)), findsOneWidget);
    await app.type(l10n.introOutcomes, 'One\n\n Two ');
    await app.tap(l10n.commonSave);
    final intro = app.creator.courses.values.single.intro!;
    expect(intro.color.code, '#12AB9F');
    expect(intro.tagline, 'Short and clear');
    expect(intro.outcomes, ['One', 'Two']);
    expect(intro.coverPath, isNotNull);
    expect(find.text(l10n.introDone), findsOneWidget);
  });

  testInBothLanguages('nothing overflows with very large text', (
    tester,
    language,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await learner(
      tester,
      language,
      courseWith(
        [
          Lesson(
            id: 'book',
            title: 'A book with a rather long title that needs two lines',
            videoId: null,
            isBook: true,
            files: book.files,
            dueAt: DateTime(2026),
          ),
        ],
        intro: const CourseIntro(
          tagline: 'A long sentence about everything in this course',
          outcomes: ['A first thing that takes more than one line to say'],
        ),
      ),
    );
    const title = 'A book with a rather long title that needs two lines';
    Future<void> scrollAndTap(String text) async {
      await tester.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await app.tap(text);
    }

    await scrollAndTap(title);
    await scrollAndTap(app.l10n.bookOpen);
    app.book.turnTo(1);
    await tester.pumpAndSettle();
    await app.back();
    expect(tester.takeException(), isNull);
  });
}
