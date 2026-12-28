import '../../l10n/generated/app_localizations.dart';

enum RankTitle { newCreator, teacher, professor, scholar }

/// How many learners a creator has reached, as a title with levels.
class Rank {
  const Rank._(this.title, this.level, this.learners);

  final RankTitle title;

  /// 1 to 3, or 0 for a new creator, who has no levels.
  final int level;

  /// The rank starts at this number of learners.
  final int learners;

  static const all = [
    Rank._(RankTitle.newCreator, 0, 0),
    Rank._(RankTitle.teacher, 1, 10),
    Rank._(RankTitle.teacher, 2, 25),
    Rank._(RankTitle.teacher, 3, 50),
    Rank._(RankTitle.professor, 1, 100),
    Rank._(RankTitle.professor, 2, 250),
    Rank._(RankTitle.professor, 3, 500),
    Rank._(RankTitle.scholar, 1, 1000),
    Rank._(RankTitle.scholar, 2, 2500),
    Rank._(RankTitle.scholar, 3, 5000),
  ];

  static Rank of(int learnerCount) =>
      all.lastWhere((rank) => rank.learners <= learnerCount);

  /// Null for the highest rank.
  static Rank? after(int learnerCount) =>
      all.where((rank) => rank.learners > learnerCount).firstOrNull;
}

String rankText(Rank rank, AppLocalizations l10n) => switch (rank.title) {
  RankTitle.newCreator => l10n.rankNew,
  RankTitle.teacher => l10n.rankTeacher(rank.level),
  RankTitle.professor => l10n.rankProfessor(rank.level),
  RankTitle.scholar => l10n.rankScholar(rank.level),
};
