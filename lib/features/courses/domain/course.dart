/// A published course as listed on Home.
class CourseSummary {
  const CourseSummary({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.creatorNickname,
    required this.lessonCount,
    required this.coverVideoId,
  });

  final String id;
  final String title;

  /// The language of the course, which can differ from the app language.
  final bool isArabic;
  final String creatorNickname;
  final int lessonCount;

  /// The first lesson's video. Null when the course has no lessons.
  final String? coverVideoId;
}

/// A course the user has started, as listed in My Learning.
class StartedCourse {
  const StartedCourse({
    required this.id,
    required this.title,
    required this.isArabic,
    required this.coverVideoId,
    required this.lessonCount,
    required this.completedCount,
  });

  final String id;

  /// Null when the course is no longer published.
  final String? title;
  final bool isArabic;
  final String? coverVideoId;
  final int lessonCount;
  final int completedCount;
}

/// A course with all its lessons.
class Course {
  const Course({
    required this.id,
    required this.title,
    required this.description,
    required this.isArabic,
    required this.creatorId,
    required this.creatorNickname,
    required this.sections,
  });

  final String id;
  final String title;
  final String description;
  final bool isArabic;
  final String creatorId;
  final String creatorNickname;
  final List<Section> sections;

  List<Lesson> get lessons => [
    for (final section in sections) ...section.lessons,
  ];

  bool get isStarted => lessons.any((lesson) => lesson.progress.isStarted);

  /// The first lesson that is not complete, or null when all are.
  Lesson? get nextLesson =>
      lessons.where((lesson) => !lesson.progress.isCompleted).firstOrNull;

  Lesson? lesson(String id) =>
      lessons.where((lesson) => lesson.id == id).firstOrNull;

  Lesson? lessonAfter(String id) =>
      lessons.skipWhile((lesson) => lesson.id != id).skip(1).firstOrNull;

  /// Replaces progress with newer values, by lesson ID.
  Course withProgress(Map<String, LessonProgress> newer) => Course(
    id: id,
    title: title,
    description: description,
    isArabic: isArabic,
    creatorId: creatorId,
    creatorNickname: creatorNickname,
    sections: [
      for (final section in sections)
        Section(
          title: section.title,
          lessons: [
            for (final lesson in section.lessons)
              Lesson(
                id: lesson.id,
                title: lesson.title,
                videoId: lesson.videoId,
                progress: newer[lesson.id] ?? lesson.progress,
              ),
          ],
        ),
    ],
  );
}

class Section {
  const Section({required this.title, required this.lessons});

  final String title;
  final List<Lesson> lessons;
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.videoId,
    this.progress = const LessonProgress(),
  });

  final String id;
  final String title;
  final String videoId;
  final LessonProgress progress;
}

/// What the server has recorded for one lesson.
class LessonProgress {
  const LessonProgress({
    this.watchedSeconds = 0,
    this.isStarted = false,
    this.isWatched = false,
    this.isCompleted = false,
  });

  final int watchedSeconds;
  final bool isStarted;

  /// 90% of the video was played.
  final bool isWatched;

  /// Watched, and the quiz, if any, is passed. Never undone.
  final bool isCompleted;

  /// The same progress after something else the server reported.
  LessonProgress updated({required bool isCompleted}) => LessonProgress(
    watchedSeconds: watchedSeconds,
    isStarted: true,
    isWatched: isWatched || isCompleted,
    isCompleted: this.isCompleted || isCompleted,
  );
}
