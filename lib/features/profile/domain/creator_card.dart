import 'dart:typed_data';

/// What learners see about a creator besides the nickname.
class CreatorCard {
  const CreatorCard({this.picture, this.learnerCount = 0});

  /// A square PNG.
  final Uint8List? picture;

  /// Different learners with an account who started a published course.
  final int learnerCount;
}
