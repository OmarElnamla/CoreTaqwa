import 'managed_course.dart';
import 'youtube_link.dart';

/// The YouTube links that a creator gives to the AI helper.
class PlanLinks {
  const PlanLinks({
    required this.playlistIds,
    required this.videoIds,
    this.unreadable = 0,
  });

  /// Finds every link in [text]. Words around the links are ignored.
  factory PlanLinks.fromText(String text) {
    final playlistIds = <String>{};
    final videoIds = <String>{};
    var unreadable = 0;
    for (final word in text.split(RegExp(r'[\s,،]+'))) {
      if (playlistIdFromLink(word) case final id?) {
        playlistIds.add(id);
      } else if (videoIdFromLink(word) case final id?) {
        videoIds.add(id);
      } else if (word.contains('://') || word.contains('youtu')) {
        unreadable++;
      }
    }
    return PlanLinks(
      playlistIds: [...playlistIds],
      videoIds: [...videoIds],
      unreadable: unreadable,
    );
  }

  /// The server has the same limits.
  static const maxVideos = 50;
  static const maxPlaylists = 5;

  final List<String> playlistIds;
  final List<String> videoIds;

  /// Links that are neither a playlist nor a video.
  final int unreadable;

  bool get isEmpty => playlistIds.isEmpty && videoIds.isEmpty;
  bool get isTooMany =>
      playlistIds.length > maxPlaylists || videoIds.length > maxVideos;
}

/// One message in the chat with the AI helper.
typedef ChatMessage = ({String text, bool isMine});

/// What the AI helper answers to a message.
class ChatAnswer {
  const ChatAnswer({
    required this.reply,
    this.plan,
    this.leftOutIds = const [],
    this.newIds = const [],
    this.rewriteQuizIds = const [],
  });

  final String reply;

  /// The course after this message, without quizzes. Null while there is none.
  final CoursePlan? plan;

  /// Videos that the creator took out, so that they can come back.
  final List<String> leftOutIds;

  /// Videos that are not in the course yet, because the AI asked first.
  final List<String> newIds;

  /// Videos whose quiz the creator wants to have written again.
  final List<String> rewriteQuizIds;
}

/// A course as the AI helper suggests it. The creator checks and changes it
/// before it is saved. No section is ever empty.
class CoursePlan {
  const CoursePlan({
    required this.title,
    required this.description,
    required this.isArabic,
    required this.sections,
    this.skipped = 0,
    this.quizQuestions = usualQuestions,
    this.quizWishes = '',
    this.minutes,
    this.isTimeFixed = false,
  });

  /// Longest message in the chat, with links. The server has the same limit.
  static const maxMessage = 6000;

  /// In the quiz after each video, unless the creator asks for another number.
  static const usualQuestions = 3;

  /// The quiz writer takes this many videos at once. The server has the same
  /// limits.
  static const quizGroup = 4;
  static const minQuizText = 200;
  static const maxQuizText = 40000;

  final String title;
  final String description;
  final bool isArabic;
  final List<PlanSection> sections;

  /// Videos that were left out, because the app cannot play them.
  final int skipped;

  /// For the quiz after each video. 0 when the creator wants no quizzes.
  final int quizQuestions;

  /// What the creator told the chat about the quizzes, such as "easy".
  final String quizWishes;

  /// About how long the course takes. Worked out from the videos, unless
  /// [isTimeFixed]. Null when unknown.
  final int? minutes;

  /// The creator said how long it takes, so the AI leaves it alone.
  final bool isTimeFixed;

  Iterable<PlanLesson> get lessons =>
      sections.expand((section) => section.lessons);

  /// This plan with the quizzes of [old], except for [rewrite].
  CoursePlan keepingQuizzes(CoursePlan? old, List<String> rewrite) {
    final before = {
      for (final lesson in old?.lessons ?? const <PlanLesson>[])
        if (!rewrite.contains(lesson.videoId)) lesson.videoId: lesson,
    };
    return withLessons((lesson) {
      final same = before[lesson.videoId];
      return same == null
          ? lesson
          : lesson.withQuiz(same.quiz, isFromText: same.isQuizFromText);
    });
  }

  CoursePlan withDetails({
    required String title,
    required String description,
    required int? minutes,
  }) => CoursePlan(
    title: title,
    description: description,
    isArabic: isArabic,
    sections: sections,
    skipped: skipped,
    quizQuestions: quizQuestions,
    quizWishes: quizWishes,
    minutes: minutes,
    isTimeFixed: minutes != null && (isTimeFixed || minutes != this.minutes),
  );

  /// The same plan after [change] to a copy of the sections.
  CoursePlan edited(void Function(List<PlanSection> sections) change) {
    final copy = [...sections];
    change(copy);
    return CoursePlan(
      title: title,
      description: description,
      isArabic: isArabic,
      sections: [
        for (final section in copy)
          if (section.lessons.isNotEmpty) section,
      ],
      skipped: skipped,
      quizQuestions: quizQuestions,
      quizWishes: quizWishes,
      minutes: minutes,
      isTimeFixed: isTimeFixed,
    );
  }

  /// The same plan after [change] to a copy of the lessons in one section.
  CoursePlan editedLessons(
    int section,
    void Function(List<PlanLesson> lessons) change,
  ) => edited((sections) {
    final lessons = [...sections[section].lessons];
    change(lessons);
    sections[section] = PlanSection(
      title: sections[section].title,
      lessons: lessons,
    );
  });

  /// The same plan with drafted questions, by video. A lesson that has a quiz
  /// already keeps it.
  CoursePlan withQuizzes(Map<String, List<QuestionDraft>> quizzes) =>
      withLessons(
        (lesson) => lesson.quiz.isEmpty && quizzes[lesson.videoId] != null
            ? lesson.withQuiz(quizzes[lesson.videoId]!)
            : lesson,
      );

  /// The same plan after [change] to every lesson.
  CoursePlan withLessons(PlanLesson Function(PlanLesson lesson) change) =>
      edited((sections) {
        for (final (index, section) in sections.indexed) {
          sections[index] = PlanSection(
            title: section.title,
            lessons: [for (final lesson in section.lessons) change(lesson)],
          );
        }
      });

  /// Moves a lesson to the end of another section.
  CoursePlan moved({required int from, required int lesson, required int to}) =>
      edited((sections) {
        final item = sections[from].lessons[lesson];
        sections[from] = PlanSection(
          title: sections[from].title,
          lessons: [...sections[from].lessons]..removeAt(lesson),
        );
        sections[to] = PlanSection(
          title: sections[to].title,
          lessons: [...sections[to].lessons, item],
        );
      });

  /// Puts a lesson at the place of another one, or behind it when that one is in
  /// another section. Place -1 is the start of a section.
  CoursePlan placed({required LessonPlace from, required LessonPlace to}) =>
      edited((sections) {
        final lessons = [
          for (final section in sections) [...section.lessons],
        ];
        final item = lessons[from.section].removeAt(from.lesson);
        final isSameSection = from.section == to.section;
        lessons[to.section].insert(
          isSameSection && to.lesson >= 0 ? to.lesson : to.lesson + 1,
          item,
        );
        for (final index in {from.section, to.section}) {
          sections[index] = PlanSection(
            title: sections[index].title,
            lessons: lessons[index],
          );
        }
      });

  /// The plan as text, for a report to the admins.
  String get asText => [
    title,
    description,
    for (final section in sections) ...[
      '# ${section.title}',
      for (final lesson in section.lessons) ...[
        '- ${lesson.title}',
        for (final question in lesson.quiz) '  ? ${question.prompt}',
      ],
    ],
  ].join('\n');
}

/// The position of a lesson in a course.
typedef LessonPlace = ({int section, int lesson});

class PlanSection {
  const PlanSection({required this.title, required this.lessons});

  final String title;
  final List<PlanLesson> lessons;
}

class PlanLesson {
  const PlanLesson({
    required this.title,
    required this.videoId,
    required this.youtubeTitle,
    this.quiz = const [],
    this.isQuizFromText = false,
  });

  final String title;
  final String videoId;

  /// Only shown next to [title], to compare them. It is never saved.
  final String youtubeTitle;

  /// Questions that the AI drafted. Empty when it knew too little.
  final List<QuestionDraft> quiz;

  /// The creator pasted a text for [quiz]. Otherwise the AI knew only the title
  /// and the description of the video.
  final bool isQuizFromText;

  PlanLesson renamed(String title) => PlanLesson(
    title: title,
    videoId: videoId,
    youtubeTitle: youtubeTitle,
    quiz: quiz,
    isQuizFromText: isQuizFromText,
  );

  PlanLesson withQuiz(List<QuestionDraft> quiz, {bool isFromText = false}) =>
      PlanLesson(
        title: title,
        videoId: videoId,
        youtubeTitle: youtubeTitle,
        quiz: quiz,
        isQuizFromText: isFromText,
      );
}
