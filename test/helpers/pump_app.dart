import 'dart:convert';
import 'dart:typed_data';

import 'package:coretaqwa/app/app.dart';
import 'package:coretaqwa/core/certificates/certificate_sharer.dart';
import 'package:coretaqwa/core/files/book_view.dart';
import 'package:coretaqwa/core/files/course_file.dart';
import 'package:coretaqwa/core/files/file_chooser.dart';
import 'package:coretaqwa/core/links/links.dart';
import 'package:coretaqwa/core/links/text_sharer.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/core/reminders/reminder_scheduler.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/settings/settings_store.dart';
import 'package:coretaqwa/core/video/lesson_player.dart';
import 'package:coretaqwa/core/video/media_player.dart';
import 'package:coretaqwa/features/auth/data/auth_repository.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/certificates/data/certificate_repository.dart';
import 'package:coretaqwa/features/courses/data/course_file_repository.dart';
import 'package:coretaqwa/features/courses/data/course_repository.dart';
import 'package:coretaqwa/features/creator/data/course_plan_repository.dart';
import 'package:coretaqwa/features/creator/data/creator_repository.dart';
import 'package:coretaqwa/features/feedback/data/feedback_repository.dart';
import 'package:coretaqwa/features/help/data/help_repository.dart';
import 'package:coretaqwa/features/lessons/data/progress_repository.dart';
import 'package:coretaqwa/features/moderation/data/moderation_repository.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';
import 'package:coretaqwa/features/quizzes/data/quiz_repository.dart';
import 'package:coretaqwa/features/reviews/data/review_repository.dart';
import 'package:coretaqwa/features/settings/presentation/legal_screen.dart';
import 'package:coretaqwa/features/study/data/study_repository.dart';
import 'package:coretaqwa/l10n/generated/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// The whole app, with fake repositories instead of Supabase.
class TestApp {
  TestApp(this.tester, this.language, {AuthStatus status = const NoSession()})
    : auth = FakeAuthRepository(status);

  final WidgetTester tester;
  final AppLanguage language;
  final FakeAuthRepository auth;
  final profiles = FakeProfileRepository();
  final settings = FakeSettingsStore();
  final progress = FakeProgressRepository();
  late final courses = FakeCourseRepository(progress);
  late final quizzes = FakeQuizRepository(progress)
    ..onEntrancePassed = courses.entered.add;
  final creator = FakeCreatorRepository();
  late final plans = FakeCoursePlanRepository(creator);
  late final certificates = FakeCertificateRepository(creator);
  late final moderation = FakeModerationRepository(creator, courses, profiles);
  final help = FakeHelpRepository();
  final feedback = FakeFeedbackRepository();
  late final reviews = FakeReviewRepository(auth, profiles);
  final study = FakeStudyRepository();
  final reminders = FakeReminderScheduler();
  final player = FakePlayer();
  final files = FakeCourseFileRepository();
  final book = FakeBook();

  /// The file the user chooses, or null when they choose none.
  ChosenFile? chosenFile;

  /// The picture the user chooses, or null when they choose none.
  Uint8List? avatar = samplePng;

  /// The crop pages that were opened, and whether the user accepts them.
  final crops = <CropShape>[];
  var acceptsCrop = true;

  final sharedPictures = <Uint8List>[];
  final sharedTexts = <String>[];

  /// Addresses opened outside the app.
  final openedLinks = <Uri>[];
  var canOpenLinks = true;

  static final englishTexts = lookupAppLocalizations(
    AppLanguage.english.locale,
  );

  AppLocalizations get l10n => lookupAppLocalizations(language.locale);

  Future<void> start({bool onboardingDone = true}) async {
    if (onboardingDone) settings.values[SettingKey.onboardingDone] = 'true';
    // The size of a small phone.
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          settingsStoreProvider.overrideWithValue(settings),
          deviceLocalesProvider.overrideWithValue([language.locale]),
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(profiles),
          courseRepositoryProvider.overrideWithValue(courses),
          progressRepositoryProvider.overrideWithValue(progress),
          quizRepositoryProvider.overrideWithValue(quizzes),
          creatorRepositoryProvider.overrideWithValue(creator),
          coursePlanRepositoryProvider.overrideWithValue(plans),
          helpRepositoryProvider.overrideWithValue(help),
          feedbackRepositoryProvider.overrideWithValue(feedback),
          reviewRepositoryProvider.overrideWithValue(reviews),
          studyRepositoryProvider.overrideWithValue(study),
          reminderSchedulerProvider.overrideWithValue(reminders),
          moderationRepositoryProvider.overrideWithValue(moderation),
          lessonPlayerBuilderProvider.overrideWithValue(player.build),
          mediaPlayerBuilderProvider.overrideWithValue(player.buildMedia),
          courseFileRepositoryProvider.overrideWithValue(files),
          bookViewBuilderProvider.overrideWithValue(book.build),
          fileChooserProvider.overrideWithValue((_) async => chosenFile),
          coverPickerProvider.overrideWithValue(() async => avatar),
          appVersionProvider.overrideWith((ref) => '1.0.0 (1)'),
          certificateRepositoryProvider.overrideWithValue(certificates),
          // Reading a picture needs real time. crop_test.dart tests the page.
          pictureCropperProvider.overrideWithValue((_, bytes, shape) async {
            crops.add(shape);
            return acceptsCrop ? bytes : null;
          }),
          avatarPickerProvider.overrideWithValue(() async => avatar),
          certificatePickerProvider.overrideWithValue(() async => avatar),
          certificateSharerProvider.overrideWithValue(
            (png, origin) async => sharedPictures.add(png),
          ),
          textSharerProvider.overrideWithValue(
            (text, origin) async => sharedTexts.add(text),
          ),
          linkOpenerProvider.overrideWithValue((address) async {
            openedLinks.add(address);
            return canOpenLinks;
          }),
        ],
        retry: (_, _) => null,
        child: const CoreTaqwaApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// Scrolls the page down until [text] is there.
  Future<void> scrollTo(String text) => tester.scrollUntilVisible(
    find.text(text),
    200,
    // A search field scrolls too, so the page is named.
    scrollable: find
        .descendant(
          of: find.byType(CustomScrollView).last,
          matching: find.byType(Scrollable),
        )
        .first,
  );

  /// Pulls the list down to load it again.
  Future<void> refresh() async {
    tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .jumpTo(0);
    await tester.pump();
    await tester.fling(
      find.byType(CustomScrollView).last,
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
  }

  Future<void> back() async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  /// Sends [message] to the AI helper.
  Future<void> say(String message) async {
    await type(l10n.chatMessage, message);
    await tester.tap(find.byTooltip(l10n.chatSend));
    await tester.pumpAndSettle();
  }

  Future<void> type(String label, String value) async {
    await tester.enterText(find.widgetWithText(TextField, label), value);
    // The page may still scroll to the field.
    await tester.pumpAndSettle();
  }

  TextDirection directionOf(Finder finder) =>
      Directionality.of(tester.element(finder.first));
}

/// One black pixel.
final samplePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Runs a widget test once in Arabic and once in English.
void testInBothLanguages(
  String description,
  Future<void> Function(WidgetTester tester, AppLanguage language) body,
) {
  for (final language in AppLanguage.values) {
    testWidgets('$description (${language.name})', (tester) async {
      await body(tester, language);
    });
  }
}
