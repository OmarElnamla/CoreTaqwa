import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/settings/settings_store.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/code_screen.dart';
import '../features/auth/presentation/delete_account_screen.dart';
import '../features/auth/presentation/email_screen.dart';
import '../features/auth/presentation/log_in_screen.dart';
import '../features/auth/presentation/set_password_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/presentation/welcome_screen.dart';
import '../features/certificates/presentation/certificate_editor_screen.dart';
import '../features/certificates/presentation/certificate_screen.dart';
import '../features/certificates/presentation/certificates_screen.dart';
import '../features/certificates/presentation/check_certificate_screen.dart';
import '../features/courses/presentation/course_screen.dart';
import '../features/creator/presentation/apply_screen.dart';
import '../features/creator/presentation/book_editor_screen.dart';
import '../features/creator/presentation/course_editor_screen.dart';
import '../features/creator/presentation/course_form_screen.dart';
import '../features/creator/presentation/course_stats_screen.dart';
import '../features/creator/presentation/create_screen.dart';
import '../features/creator/presentation/intro_editor_screen.dart';
import '../features/creator/presentation/lesson_editor_screen.dart';
import '../features/creator/presentation/marking_screen.dart';
import '../features/creator/presentation/plan_course_screen.dart';
import '../features/creator/presentation/quiz_editor_screen.dart';
import '../features/feedback/presentation/feedback_inbox_screen.dart';
import '../features/feedback/presentation/send_feedback_screen.dart';
import '../features/help/presentation/help_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/learning/presentation/learning_screen.dart';
import '../features/lessons/presentation/lesson_screen.dart';
import '../features/moderation/presentation/applications_screen.dart';
import '../features/moderation/presentation/blocked_creators_screen.dart';
import '../features/moderation/presentation/report_screen.dart';
import '../features/moderation/presentation/reports_screen.dart';
import '../features/moderation/presentation/review_course_screen.dart';
import '../features/moderation/presentation/review_queue_screen.dart';
import '../features/moderation/presentation/trusted_accounts_screen.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/profile/presentation/edit_account_screen.dart';
import '../features/profile/presentation/nickname_screen.dart';
import '../features/profile/presentation/person_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/settings/presentation/legal_document_screen.dart';
import '../features/settings/presentation/legal_screen.dart';
import '../features/study/presentation/notes_screen.dart';
import '../features/study/presentation/practice_screen.dart';
import 'app_shell.dart';
import 'routes.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // Re-checks the redirect whenever the user's status changes.
  final statusChanged = ValueNotifier(0);
  ref.listen(authControllerProvider, (_, _) => statusChanged.value++);

  final rootKey = GlobalKey<NavigatorState>();
  // A course from a link, until the user is in the app.
  String? waitingLink;
  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: Routes.splash,
    refreshListenable: statusChanged,
    redirect: (_, state) {
      final isLink = state.uri.hasScheme;
      if (isLink) waitingLink = linkedCourse(state.uri);
      final path = isLink ? waitingLink ?? Routes.home : state.uri.path;
      final elsewhere = redirectFor(
        status: ref.read(authControllerProvider),
        onboardingDone:
            ref.read(settingsStoreProvider).read(SettingKey.onboardingDone) !=
            null,
        path: path,
      );
      final target = elsewhere ?? path;
      if (waitingLink case final link?
          when target == link || target == Routes.home) {
        waitingLink = null;
        return link;
      }
      return isLink ? target : elsewhere;
    },
    // A link to a page that does not exist.
    onException: (_, _, router) => router.go(Routes.home),
    routes: _routes(ref, rootKey),
  );
  ref.onDispose(() {
    router.dispose();
    statusChanged.dispose();
  });
  return router;
});

List<RouteBase> _routes(Ref ref, GlobalKey<NavigatorState> rootKey) {
  GoRoute page(
    String path,
    Widget screen, [
    List<RouteBase> routes = const [],
  ]) => GoRoute(
    path: path,
    parentNavigatorKey: rootKey,
    builder: (_, _) => screen,
    routes: routes,
  );

  GoRoute codeRoute() => GoRoute(
    path: Routes.code,
    parentNavigatorKey: rootKey,
    // Without a sent code there is nothing to type: go back one step.
    redirect: (_, state) => ref.read(pendingCodeProvider) == null
        ? state.uri.path.replaceFirst('/${Routes.code}', '')
        : null,
    builder: (_, _) => CodeScreen(pending: ref.read(pendingCodeProvider)!),
  );

  GoRoute logInRoute() => page(Routes.logIn, const LogInScreen(), [
    page(
      Routes.forgotPassword,
      const EmailScreen(purpose: CodePurpose.resetPassword),
      [codeRoute()],
    ),
  ]);

  GoRoute legalRoute() => page(Routes.legal, const LegalScreen(), [
    page(Routes.privacy, const LegalDocumentScreen(page: LegalPage.privacy)),
    page(Routes.terms, const LegalDocumentScreen(page: LegalPage.terms)),
  ]);

  GoRoute personRoute() => GoRoute(
    path: Routes.personSegment,
    parentNavigatorKey: rootKey,
    builder: (_, state) => PersonScreen(
      userId: state.pathParameters['userId']!,
      location: state.matchedLocation,
    ),
  );

  GoRoute courseRoute() => GoRoute(
    path: Routes.courseSegment,
    parentNavigatorKey: rootKey,
    builder: (_, state) => CourseScreen(
      courseId: state.pathParameters['courseId']!,
      location: state.matchedLocation,
    ),
    routes: [
      personRoute(),
      GoRoute(
        path: Routes.lessonSegment,
        parentNavigatorKey: rootKey,
        builder: (_, state) => LessonScreen(
          courseId: state.pathParameters['courseId']!,
          lessonId: state.pathParameters['lessonId']!,
          courseLocation: state.matchedLocation.split('/lesson/').first,
        ),
      ),
      GoRoute(
        path: 'certificate',
        parentNavigatorKey: rootKey,
        builder: (_, state) =>
            CertificateScreen(courseId: state.pathParameters['courseId']!),
      ),
      GoRoute(
        path: 'report',
        parentNavigatorKey: rootKey,
        builder: (_, state) => ReportScreen(
          courseId: state.pathParameters['courseId']!,
          courseLocation: state.matchedLocation.replaceFirst('/report', ''),
        ),
      ),
    ],
  );

  /// A page that needs IDs from the address.
  GoRoute idPage(
    String path,
    Widget Function(Map<String, String> ids) screen, [
    List<RouteBase> routes = const [],
  ]) => GoRoute(
    path: path,
    parentNavigatorKey: rootKey,
    builder: (_, state) => screen(state.pathParameters),
    routes: routes,
  );

  GoRoute editorRoute() => idPage(
    Routes.courseSegment,
    (ids) => CourseEditorScreen(courseId: ids['courseId']!),
    [
      idPage('details', (ids) => CourseFormScreen(courseId: ids['courseId'])),
      idPage(
        'certificate',
        (ids) => CertificateEditorScreen(courseId: ids['courseId']!),
      ),
      idPage('stats', (ids) => CourseStatsScreen(courseId: ids['courseId']!)),
      idPage(
        'entrance',
        (ids) => EntranceExamEditorScreen(courseId: ids['courseId']!),
      ),
      idPage(
        'section/:sectionId/new-lesson',
        (ids) => LessonEditorScreen.create(
          courseId: ids['courseId']!,
          sectionId: ids['sectionId']!,
        ),
      ),
      idPage(
        'section/:sectionId/new-quiz',
        (ids) => LessonEditorScreen.createQuiz(
          courseId: ids['courseId']!,
          sectionId: ids['sectionId']!,
        ),
      ),
      idPage(
        'section/:sectionId/new-book',
        (ids) => NewBookScreen(
          courseId: ids['courseId']!,
          sectionId: ids['sectionId']!,
        ),
      ),
      idPage('intro', (ids) => IntroEditorScreen(courseId: ids['courseId']!)),
      idPage(
        Routes.lessonSegment,
        (ids) => LessonEditorScreen.edit(
          courseId: ids['courseId']!,
          lessonId: ids['lessonId']!,
        ),
        [
          idPage(
            'quiz',
            (ids) => QuizEditorScreen(
              courseId: ids['courseId']!,
              lessonId: ids['lessonId']!,
            ),
          ),
        ],
      ),
    ],
  );

  GoRoute reviewRoute(String list) => idPage(
    Routes.courseSegment,
    (ids) => ReviewCourseScreen(courseId: ids['courseId']!, listLocation: list),
    [personRoute()],
  );

  StatefulShellBranch tab(
    String path,
    Widget screen, [
    List<RouteBase> routes = const [],
  ]) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => screen, routes: routes)],
  );

  return [
    page(Routes.splash, const SplashScreen()),
    page(Routes.onboarding, const OnboardingScreen(), [
      logInRoute(),
      legalRoute(),
    ]),
    page(Routes.welcome, const WelcomeScreen(), [logInRoute(), legalRoute()]),
    page(Routes.setPassword, const SetPasswordScreen()),
    StatefulShellRoute.indexedStack(
      parentNavigatorKey: rootKey,
      builder: (_, _, shell) => AppShell(shell: shell),
      branches: [
        tab(Routes.home, const HomeScreen(), [courseRoute()]),
        tab(Routes.learning, const LearningScreen(), [
          courseRoute(),
          page('practice', const PracticeScreen()),
          page('notes', const NotesScreen()),
        ]),
        tab(Routes.create, const CreateScreen(), [
          page('new', const CourseFormScreen(), [
            page('ai', const PlanCourseScreen()),
          ]),
          page('apply', const ApplyScreen()),
          page('marking', const MarkingScreen()),
          editorRoute(),
        ]),
        tab(Routes.profile, const ProfileScreen(), [
          logInRoute(),
          page(Routes.signUp, const EmailScreen(purpose: CodePurpose.signUp), [
            codeRoute(),
          ]),
          page('nickname', const NicknameScreen()),
          page('edit', const EditAccountScreen()),
          page('feedback', const SendFeedbackScreen()),
          page('feedback-inbox', const FeedbackInboxScreen()),
          page('trusted', const TrustedAccountsScreen()),
          personRoute(),
          page('check-certificate', const CheckCertificateScreen()),
          page('help', const HelpScreen()),
          page('delete-account', const DeleteAccountScreen()),
          page('blocked', const BlockedCreatorsScreen()),
          page('certificates', const CertificatesScreen(), [
            idPage(
              ':courseId',
              (ids) => CertificateScreen(courseId: ids['courseId']!),
            ),
          ]),
          page('applications', const ApplicationsScreen()),
          page('review', const ReviewQueueScreen(), [
            reviewRoute(Routes.reviewQueue),
          ]),
          page('reports', const ReportsScreen(), [
            reviewRoute(Routes.reports),
            personRoute(),
          ]),
          legalRoute(),
        ]),
      ],
    ),
  ];
}
