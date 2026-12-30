import '../../../core/files/course_file.dart';
import '../../../core/files/reading_time.dart';
import '../../courses/domain/course_intro.dart';

/// Where a course is on its way to being public.
enum CourseStatus {
  draft('draft'),
  pendingReview('pending_review'),
  published('published'),
  rejected('rejected');

  const CourseStatus(this.code);

  factory CourseStatus.fromCode(String code) =>
      values.firstWhere((status) => status.code == code);

  /// The name in the database.
  final String code;

  /// Waiting and published courses are locked, so that nobody can change
  /// what an admin approved.
  bool get isEditable => this == draft || this == rejected;
}

/// A course in the creator's own list.
class OwnCourse {
  const OwnCourse({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.status,
    required this.rejectionReason,
    this.opensAt,
    this.closesAt,
  });

  final String id;
  final String title;
  final bool isArabic;
  final CourseStatus status;
  final String? rejectionReason;
  final DateTime? opensAt;
  final DateTime? closesAt;

  bool get isUpcoming => _isUpcoming(status, opensAt);
  bool get isClosed => _isClosed(status, closesAt);
}

/// Learners see the course, but its lessons are locked until it opens.
bool _isUpcoming(CourseStatus status, DateTime? opensAt) =>
    status == CourseStatus.published &&
    opensAt != null &&
    opensAt.isAfter(DateTime.now());

/// The time of a limited course is over. It is still published, so it stays
/// locked, but learners cannot open it.
bool _isClosed(CourseStatus status, DateTime? closesAt) =>
    status == CourseStatus.published &&
    closesAt != null &&
    !closesAt.isAfter(DateTime.now());

/// What the creator types about a course.
class CourseDetails {
  const CourseDetails({
    this.title = '',
    this.description = '',
    this.isArabic = true,
    this.trailerVideoId,
    this.opensAt,
    this.openDays,
    this.closesAt,
    this.minutes,
  });

  static const minTitle = 3;
  static const maxTitle = 100;
  static const maxDescription = 2000;
  static const maxOpenDays = 365;
  static const defaultOpenDays = 7;
  static const maxHours = 99;

  final String title;
  final String description;
  final bool isArabic;
  final String? trailerVideoId;

  /// Null when the course opens as soon as it is approved.
  final DateTime? opensAt;

  /// How long the course is open. At most one of this and [closesAt] is set.
  /// The course never closes when both are null.
  final int? openDays;

  /// The closing time the creator chose.
  final DateTime? closesAt;

  /// How long the course takes, as the creator says. Never from YouTube.
  final int? minutes;
}

/// A course as its creator or an admin sees it, with the correct answers.
class ManagedCourse {
  const ManagedCourse({
    required this.id,
    required this.creatorId,
    required this.creatorNickname,
    required this.details,
    required this.status,
    required this.rejectionReason,
    required this.submittedAt,
    required this.sections,
    this.closesAt,
    this.hasCertificate = false,
    this.groupLink,
    this.entranceExam = const [],
    this.intro,
  });

  /// Learners need this score in the entrance exam.
  static const entrancePassPercent = 70;

  final String id;
  final String creatorId;
  final String creatorNickname;
  final CourseDetails details;
  final CourseStatus status;
  final String? rejectionReason;

  /// Exactly as the server sent it. An approval must name this moment, so it
  /// is never rounded or converted.
  final String? submittedAt;
  final List<ManagedSection> sections;

  /// Set by the server on approval, also when the creator chose days.
  final DateTime? closesAt;

  /// Learners who pass every quiz get a certificate.
  final bool hasCertificate;

  /// The course's group on WhatsApp or Telegram.
  final String? groupLink;

  /// Empty when learners can open the lessons at once.
  final List<QuestionDraft> entranceExam;

  /// Null when the creator added nothing to the course page.
  final CourseIntro? intro;

  bool get isUpcoming => _isUpcoming(status, details.opensAt);
  bool get isClosed => _isClosed(status, closesAt);

  bool get isArabic => details.isArabic;

  ManagedLesson? lesson(String id) => sections
      .expand((section) => section.lessons)
      .where((lesson) => lesson.id == id)
      .firstOrNull;
}

class ManagedSection {
  const ManagedSection({
    required this.id,
    required this.title,
    required this.lessons,
  });

  static const maxTitle = 100;

  final String id;
  final String title;
  final List<ManagedLesson> lessons;
}

/// A video or a book, with or without a quiz, or a quiz alone.
class ManagedLesson {
  const ManagedLesson({
    required this.id,
    required this.details,
    required this.quiz,
    this.files = const [],
  });

  final String id;
  final LessonDetails details;

  /// Empty when the lesson has no quiz.
  final List<QuestionDraft> quiz;

  /// The book, or the recordings of a video.
  final List<CourseFile> files;

  bool get isQuiz =>
      details.videoId == null && !details.isBook && !details.isMedia;

  CourseFile? get book => files.where((file) => file.isBook).firstOrNull;
  List<CourseFile> get recordings => [
    for (final file in files)
      if (!file.isBook) file,
  ];
}

/// What the creator types about a lesson.
class LessonDetails {
  const LessonDetails({
    required this.title,
    required this.videoId,
    this.passPercent = defaultPassPercent,
    this.isBook = false,
    this.isMedia = false,
    this.isSingleAttempt = false,
    this.unlocksNext = false,
    this.dueAt,
    this.readingTime,
  });

  static const maxTitle = 100;
  static const defaultPassPercent = 70;

  final String title;

  /// Null for a book, a separate quiz and a lesson with own files only.
  final String? videoId;
  final int passPercent;

  /// Chosen once, when the lesson is made.
  final bool isBook;

  /// The creator's own video or sound, without YouTube.
  final bool isMedia;

  /// Learners can take the quiz only once.
  final bool isSingleAttempt;

  /// Everything after it stays hidden until the learner passes the quiz.
  final bool unlocksNext;

  /// When learners should finish it. Null when they can take their time.
  final DateTime? dueAt;

  /// Only for a book.
  final ReadingTime? readingTime;
}

enum QuestionType {
  multipleChoice('multiple_choice'),
  trueFalse('true_false'),

  /// The learner types, and the creator marks.
  typed('typed');

  const QuestionType(this.code);

  factory QuestionType.fromCode(String code) =>
      values.firstWhere((type) => type.code == code);

  final String code;
}

/// One question in the quiz editor.
class QuestionDraft {
  const QuestionDraft({
    required this.type,
    this.prompt = '',
    this.choices = const ['', ''],
    this.correct,
  });

  static const maxQuestions = 50;
  static const maxPrompt = 500;
  static const minChoices = 2;
  static const maxChoices = 6;
  static const maxChoice = 200;

  final QuestionType type;
  final String prompt;

  /// Only for multiple choice. For true/false the server writes them, in the
  /// course language.
  final List<String> choices;

  /// The index of the correct choice. Null while none is chosen.
  /// For true/false, 0 means true and 1 means false.
  final int? correct;

  QuestionProblem? get problem {
    if (prompt.trim().isEmpty) return QuestionProblem.noPrompt;
    if (type == QuestionType.typed) return null;
    if (type == QuestionType.multipleChoice &&
        choices.any((choice) => choice.trim().isEmpty)) {
      return QuestionProblem.emptyChoice;
    }
    if (correct == null) return QuestionProblem.noCorrectAnswer;
    return null;
  }
}

enum QuestionProblem { noPrompt, emptyChoice, noCorrectAnswer }

/// Typed answers of one learner, who stays nameless.
class AttemptToMark {
  const AttemptToMark({
    required this.id,
    required this.courseTitle,
    required this.lessonTitle,
    required this.isArabic,
    required this.answers,
  });

  final String id;
  final String courseTitle;
  final String lessonTitle;

  /// The language of the course.
  final bool isArabic;
  final List<TypedAnswer> answers;
}

class TypedAnswer {
  const TypedAnswer({
    required this.position,
    required this.prompt,
    required this.text,
  });

  /// Identifies the answer in its attempt.
  final int position;
  final String prompt;
  final String text;
}

/// Why the server did not accept a submission.
enum CourseProblem {
  noSections('no_sections'),
  emptySection('empty_section'),
  emptyQuiz('empty_quiz'),
  emptyBook('empty_book'),
  emptyLesson('empty_lesson'),
  missingAnswer('missing_answer'),
  certificateWithoutQuiz('certificate_without_quiz'),
  gateWithoutQuiz('gate_without_quiz'),
  closingPassed('closing_passed');

  const CourseProblem(this.code);

  factory CourseProblem.fromCode(String code) =>
      values.firstWhere((problem) => problem.code == code);

  final String code;
}

/// Numbers about one course, for its creator. Guests are only counted.
class CourseStats {
  const CourseStats({
    required this.learners,
    required this.guests,
    required this.startedThisWeek,
    required this.finished,
    required this.certificates,
    required this.entered,
  });

  /// People with an account who started it, without the creator.
  final int learners;
  final int guests;
  final int startedThisWeek;

  /// Completed every lesson.
  final int finished;
  final int certificates;

  /// Passed the entrance exam.
  final int entered;
}

/// A question that many learners got wrong at their first try.
typedef HardQuestion = ({
  String prompt,
  String lessonTitle,
  int learnerCount,
  int wrongPercent,
});

/// A learner with an account, as the creator of the course sees them.
class CourseLearner {
  const CourseLearner({
    required this.nickname,
    required this.completedCount,
    required this.lessonCount,
    required this.lastActiveAt,
    required this.hasCertificate,
    this.lateCount = 0,
  });

  final String nickname;
  final int completedCount;
  final int lessonCount;
  final DateTime lastActiveAt;
  final bool hasCertificate;

  /// Lessons that should be finished by now and are not.
  final int lateCount;
}
