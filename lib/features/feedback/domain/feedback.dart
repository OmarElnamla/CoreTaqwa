/// The database uses the same names.
enum FeedbackKind { problem, idea, other }

/// A message about the app, as an admin sees it. It does not say who sent it.
class AppFeedback {
  const AppFeedback({
    required this.id,
    required this.kind,
    required this.body,
    required this.sentAt,
  });

  /// The database has the same limit.
  static const maxBody = 1000;

  final String id;
  final FeedbackKind kind;
  final String body;
  final DateTime sentAt;
}
