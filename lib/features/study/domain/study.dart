import '../../quizzes/domain/quiz.dart';

/// Days in a row with a quiz or a book page. Watching never counts.
typedef Streak = ({int days, bool isToday});

/// A question the user got wrong, with where it comes from.
class Mistake {
  const Mistake({
    required this.question,
    required this.courseTitle,
    required this.lessonTitle,
    required this.isArabic,
  });

  final Question question;
  final String courseTitle;
  final String lessonTitle;
  final bool isArabic;
}

/// A private note about a lesson.
class LessonNote {
  const LessonNote({
    required this.lessonId,
    required this.body,
    this.lessonTitle,
    this.courseId,
    this.courseTitle,
    this.isArabic = false,
  });

  static const maxBody = 2000;

  final String lessonId;
  final String body;

  /// These are null while the lesson is not available.
  final String? lessonTitle;
  final String? courseId;
  final String? courseTitle;
  final bool isArabic;
}

/// Something the user should finish by a day, in a course they started.
class DueItem {
  const DueItem({
    required this.lessonId,
    required this.lessonTitle,
    required this.courseTitle,
    required this.dueAt,
  });

  final String lessonId;
  final String lessonTitle;
  final String courseTitle;
  final DateTime dueAt;
}
