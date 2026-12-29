/// A book, or a recording to download. It was either uploaded or is a public
/// file on Google Drive.
class CourseFile {
  const CourseFile({
    required this.id,
    required this.title,
    required this.isBook,
    this.isAudio = false,
    this.driveId,
    this.path,
  }) : assert((driveId == null) != (path == null), 'A file has one place');

  factory CourseFile.fromRow(Map<String, dynamic> row) => CourseFile(
    id: row['id'] as String,
    title: row['title'] as String,
    isBook: row['kind'] == 'book',
    isAudio: row['is_audio'] as bool? ?? false,
    driveId: row['drive_id'] as String?,
    path: row['path'] as String?,
  );

  static const maxTitle = 100;

  /// The free plan of the server takes no larger file.
  static const maxBytes = 50 * 1024 * 1024;
  static const maxRecordings = 5;

  static const bookEndings = ['pdf'];
  static const videoEndings = ['mp4'];
  static const audioEndings = ['mp3', 'm4a'];

  final String id;
  final String title;
  final bool isBook;

  /// A sound without a picture.
  final bool isAudio;
  final String? driveId;

  /// Where the uploaded file is on the server.
  final String? path;

  /// The page of Google Drive that shows the file. Null for an upload.
  Uri? get drivePage => switch (driveId) {
    final id? => Uri.https('drive.google.com', '/file/d/$id/view'),
    null => null,
  };

  /// The file itself. `confirm` skips the page that Google shows for files it
  /// is too large to scan.
  Uri? get driveDownload => switch (driveId) {
    final id? => Uri.https('drive.usercontent.google.com', '/download', {
      'id': id,
      'export': 'download',
      'confirm': 't',
    }),
    null => null,
  };
}

/// A file that the creator chose on the phone.
class ChosenFile {
  const ChosenFile({
    required this.name,
    required this.path,
    required this.bytes,
  });

  final String name;

  /// On the phone.
  final String path;

  /// Its size.
  final int bytes;

  String get ending => name.split('.').last.toLowerCase();

  /// The name without its ending, as a first title.
  String get title {
    final dot = name.lastIndexOf('.');
    return (dot > 0 ? name.substring(0, dot) : name)
        .replaceAll('_', ' ')
        .trim();
  }
}

final _driveId = RegExp(r'^[A-Za-z0-9_-]{20,100}$');

/// Finds the ID of a file in a Google Drive link, or returns null. A folder is
/// not a file.
String? driveIdFromLink(String text) {
  final link = text.trim();
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  const hosts = {'drive.google.com', 'drive.usercontent.google.com'};
  if (!hosts.contains(uri.host.toLowerCase())) return null;
  try {
    final id = switch (uri.pathSegments) {
      ['file', 'd', final id, ...] => id,
      // Opened by the second or a later account of the browser.
      ['file', 'u', _, 'd', final id, ...] => id,
      ['open' || 'uc' || 'download', ...] => uri.queryParameters['id'],
      _ => null,
    };
    return id != null && _driveId.hasMatch(id) ? id : null;
  } on FormatException {
    // Broken % codes in the link.
    return null;
  }
}
