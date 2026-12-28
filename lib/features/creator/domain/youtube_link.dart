final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// Finds the video ID in a YouTube link, or returns null.
///
/// Understands links to normal videos, Shorts, live videos and embeds, with or
/// without `https://`.
String? videoIdFromLink(String text) {
  final link = text.trim();
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  final segments = uri.pathSegments;
  final id = switch (uri.host.toLowerCase()) {
    'youtu.be' => segments.firstOrNull,
    'youtube.com' ||
    'www.youtube.com' ||
    'm.youtube.com' ||
    'music.youtube.com' ||
    'www.youtube-nocookie.com' => switch (segments) {
      ['watch', ...] => _queryValue(uri, 'v'),
      ['shorts' || 'live' || 'embed', final id, ...] => id,
      _ => null,
    },
    _ => null,
  };
  return id != null && _videoId.hasMatch(id) ? id : null;
}

final _playlistId = RegExp(r'^[A-Za-z0-9_-]{2,64}$');

/// The start of playlists that everyone can open. Others belong to one viewer,
/// such as mixes and "Watch later".
final _publicPlaylist = RegExp('^(PL|UU|FL|OLAK5uy_)');

/// Finds the playlist ID in a YouTube link, or returns null. A link to a video
/// inside a public playlist also counts.
String? playlistIdFromLink(String text) {
  final link = text.trim();
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  const hosts = {
    'youtu.be',
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
  };
  if (!hosts.contains(uri.host.toLowerCase())) return null;
  final id = _queryValue(uri, 'list');
  return id != null && _playlistId.hasMatch(id) && _publicPlaylist.hasMatch(id)
      ? id
      : null;
}

String? _queryValue(Uri uri, String key) {
  try {
    return uri.queryParameters[key];
  } on FormatException {
    // Broken % codes in the link.
    return null;
  }
}

String linkFromVideoId(String videoId) => 'https://youtu.be/$videoId';
