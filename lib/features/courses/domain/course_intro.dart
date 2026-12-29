import '../../../core/theme/intro_colors.dart';

/// What makes the page of a course special: a color, a picture and a few words
/// about what learners get.
class CourseIntro {
  const CourseIntro({
    this.color = IntroColor.teal,
    this.tagline = '',
    this.audience = '',
    this.outcomes = const [],
    this.coverPath,
  });

  factory CourseIntro.fromRow(Map<String, dynamic> row) => CourseIntro(
    color: IntroColor.fromCode(row['color'] as String),
    tagline: row['tagline'] as String,
    audience: row['audience'] as String,
    outcomes: (row['outcomes'] as List<dynamic>).cast<String>(),
    coverPath: row['cover_path'] as String?,
  );

  static const maxTagline = 120;
  static const maxAudience = 300;
  static const maxOutcomes = 6;
  static const maxOutcome = 120;

  final IntroColor color;

  /// One sentence below the title.
  final String tagline;

  /// Who the course is for.
  final String audience;

  /// What learners will know afterwards.
  final List<String> outcomes;
  final String? coverPath;
}
