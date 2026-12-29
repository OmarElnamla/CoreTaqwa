import 'dart:typed_data';

import '../../../core/widgets/account_badge.dart';

/// What a user can change about the own account.
class OwnProfile {
  const OwnProfile({
    required this.nickname,
    this.bio = '',
    this.link,
    this.showsEmail = false,
  });

  /// The database has the same limits.
  static const maxBio = 300;
  static const maxLink = 200;

  static final _link = RegExp(r'^https://[^\s/?#@]+\.[^\s/?#@]+([/?#]\S*)?$');

  /// Null when none is chosen yet.
  final String? nickname;
  final String bio;

  /// A web address that starts with https.
  final String? link;

  /// The email stays hidden unless the user turns this on.
  final bool showsEmail;

  /// The address that [text] means. Empty when there is none, and null when it
  /// is not a web address.
  static String? linkFrom(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    final address = trimmed.contains('://')
        ? trimmed.replaceFirst(
            RegExp('^https?://', caseSensitive: false),
            'https://',
          )
        : 'https://$trimmed';
    return address.length <= maxLink &&
            _link.hasMatch(address) &&
            Uri.tryParse(address) != null
        ? address
        : null;
  }
}

/// What everyone sees about a person.
class PublicProfile {
  const PublicProfile({
    required this.nickname,
    this.bio = '',
    this.link,
    this.email,
    this.picture,
    this.learnerCount = 0,
    this.isCreator = false,
    this.badge,
  });

  final String nickname;
  final String bio;
  final String? link;

  /// Null unless the person chose to show it.
  final String? email;
  final Uint8List? picture;
  final int learnerCount;

  /// Has at least one course that is open.
  final bool isCreator;
  final AccountBadge? badge;
}
