import '../features/auth/domain/auth_status.dart';

/// Every address in the app.
abstract final class Routes {
  static const splash = '/splash';
  static const onboarding = '/onboarding';
  static const welcome = '/welcome';
  static const setPassword = '/set-password';

  static const home = '/home';
  static const learning = '/learning';
  static const create = '/create';
  static const profile = '/profile';

  // Relative segments, reused under several parents so Back works everywhere.
  static const logIn = 'log-in';
  static const forgotPassword = 'forgot-password';
  static const signUp = 'sign-up';
  static const code = 'code';
  static const legal = 'legal';
  static const privacy = 'privacy';
  static const terms = 'terms';

  static const onboardingLogIn = '$onboarding/$logIn';
  static const onboardingLegal = '$onboarding/$legal';
  static const welcomeLogIn = '$welcome/$logIn';
  static const profileLogIn = '$profile/$logIn';
  static const profileSignUp = '$profile/$signUp';
  static const profileLegal = '$profile/$legal';
  static const profileTerms = '$profileLegal/$terms';
  static const nickname = '$profile/nickname';
  static const editAccount = '$profile/edit';
  static const feedback = '$profile/feedback';
  static const feedbackInbox = '$profile/feedback-inbox';
  static const trusted = '$profile/trusted';
  static const help = '$profile/help';
  static const deleteAccount = '$profile/delete-account';
  static const checkCertificate = '$profile/check-certificate';

  // Courses open under Home or My Learning, so Back returns to the same list.
  static const courseSegment = 'course/:courseId';
  static const lessonSegment = 'lesson/:lessonId';
  static const personSegment = 'person/:userId';

  static const practice = '$learning/practice';
  static const notes = '$learning/notes';

  static const newCourse = '$create/new';
  static const planCourse = '$newCourse/ai';
  static const apply = '$create/apply';
  static const marking = '$create/marking';
  static const applications = '$profile/applications';
  static const reviewQueue = '$profile/review';
  static const reports = '$profile/reports';
  static const blocked = '$profile/blocked';
  static const certificates = '$profile/certificates';

  static String ownCertificate(String courseId) => '$certificates/$courseId';

  static String editCourse(String courseId) => '$create/course/$courseId';
  static String courseDetails(String courseId) =>
      '${editCourse(courseId)}/details';
  static String editCertificate(String courseId) =>
      '${editCourse(courseId)}/certificate';
  static String editEntranceExam(String courseId) =>
      '${editCourse(courseId)}/entrance';
  static String courseStats(String courseId) => '${editCourse(courseId)}/stats';
  static String newLesson(String courseId, String sectionId) =>
      '${editCourse(courseId)}/section/$sectionId/new-lesson';
  static String newQuiz(String courseId, String sectionId) =>
      '${editCourse(courseId)}/section/$sectionId/new-quiz';
  static String newBook(String courseId, String sectionId) =>
      '${editCourse(courseId)}/section/$sectionId/new-book';
  static String editIntro(String courseId) => '${editCourse(courseId)}/intro';
  static String editLesson(String courseId, String lessonId) =>
      '${editCourse(courseId)}/lesson/$lessonId';
  static String editQuiz(String courseId, String lessonId) =>
      '${editLesson(courseId, lessonId)}/quiz';

  /// [list] is [reviewQueue] or [reports], so Back returns to the same list.
  static String review(String list, String courseId) =>
      '$list/course/$courseId';

  /// The page of a person, on top of the page at [location].
  static String person(String location, String userId) =>
      '$location/person/$userId';

  static String certificate(String courseLocation) =>
      '$courseLocation/certificate';
  static String report(String courseLocation) => '$courseLocation/report';
  static String course(String tab, String courseId) => '$tab/course/$courseId';
  static String lesson(String courseLocation, String lessonId) =>
      '$courseLocation/lesson/$lessonId';
}

/// The course page that a link from outside the app asks for, such as
/// `coretaqwa://open/home/course/ID`. Null for every other address, so that a
/// link can open nothing else.
String? linkedCourse(Uri link) =>
    link.scheme == 'coretaqwa' &&
        RegExp(r'^/home/course/[\w-]+$').hasMatch(link.path)
    ? link.path
    : null;

/// Decides where the user belongs. Returns null to stay on [path].
String? redirectFor({
  required AuthStatus status,
  required bool onboardingDone,
  required String path,
}) {
  bool under(String parent) => path == parent || path.startsWith('$parent/');

  switch (status) {
    case Restoring():
      return path == Routes.splash ? null : Routes.splash;
    case NoSession():
      final start = onboardingDone ? Routes.welcome : Routes.onboarding;
      return under(start) ? null : start;
    case PasswordPending():
      return path == Routes.setPassword ? null : Routes.setPassword;
    case Guest():
      if (path == Routes.nickname ||
          path == Routes.editAccount ||
          path == Routes.feedbackInbox ||
          path == Routes.trusted ||
          path == Routes.deleteAccount ||
          under(Routes.certificates) ||
          under(Routes.applications) ||
          under(Routes.reviewQueue) ||
          under(Routes.reports)) {
        return Routes.profile;
      }
      // The tab itself explains why an account is needed.
      if (path.startsWith('${Routes.create}/')) return Routes.create;
      final entering =
          under(Routes.splash) ||
          under(Routes.onboarding) ||
          under(Routes.welcome) ||
          under(Routes.setPassword);
      return entering ? Routes.home : null;
    case Registered():
      // The password screen continues to the nickname screen by itself.
      final leaving =
          under(Routes.splash) ||
          under(Routes.onboarding) ||
          under(Routes.welcome) ||
          under(Routes.profileLogIn) ||
          under(Routes.profileSignUp);
      return leaving ? Routes.home : null;
  }
}
