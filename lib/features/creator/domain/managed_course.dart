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
  });

  final String id;
  final String title;
  final bool isArabic;
  final CourseStatus status;
  final String? rejectionReason;
}

/// What the creator types about a course.
class CourseDetails {
  const CourseDetails({
    this.title = '',
    this.description = '',
    this.isArabic = true,
  });

  static const minTitle = 3;
  static const maxTitle = 100;
  static const maxDescription = 2000;

  final String title;
  final String description;
  final bool isArabic;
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
  });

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

class ManagedLesson {
  const ManagedLesson({
    required this.id,
    required this.details,
    required this.quiz,
  });

  final String id;
  final LessonDetails details;

  /// Empty when the lesson has no quiz.
  final List<QuestionDraft> quiz;
}

/// What the creator types about a lesson.
class LessonDetails {
  const LessonDetails({
    required this.title,
    required this.videoId,
    this.passPercent = defaultPassPercent,
  });

  static const maxTitle = 100;
  static const defaultPassPercent = 70;

  final String title;
  final String videoId;
  final int passPercent;
}

/// One question in the quiz editor.
class QuestionDraft {
  const QuestionDraft({
    required this.isTrueFalse,
    this.prompt = '',
    this.choices = const ['', ''],
    this.correct,
  });

  static const maxQuestions = 50;
  static const maxPrompt = 500;
  static const minChoices = 2;
  static const maxChoices = 6;
  static const maxChoice = 200;

  final bool isTrueFalse;
  final String prompt;

  /// For true/false the server writes them, in the course language.
  final List<String> choices;

  /// The index of the correct choice. Null while none is chosen.
  /// For true/false, 0 means true and 1 means false.
  final int? correct;

  QuestionProblem? get problem {
    if (prompt.trim().isEmpty) return QuestionProblem.noPrompt;
    if (!isTrueFalse && choices.any((choice) => choice.trim().isEmpty)) {
      return QuestionProblem.emptyChoice;
    }
    if (correct == null) return QuestionProblem.noCorrectAnswer;
    return null;
  }
}

enum QuestionProblem { noPrompt, emptyChoice, noCorrectAnswer }

/// Why the server did not accept a submission.
enum CourseProblem {
  noSections('no_sections'),
  emptySection('empty_section'),
  missingAnswer('missing_answer');

  const CourseProblem(this.code);

  factory CourseProblem.fromCode(String code) =>
      values.firstWhere((problem) => problem.code == code);

  final String code;
}
