import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../../../core/files/course_file.dart';

final courseFileRepositoryProvider = Provider<CourseFileRepository>(
  (ref) => SupabaseCourseFileRepository(),
);

/// The cover of a course, by its place on the server.
final coverProvider = FutureProvider.autoDispose.family<Uint8List, String>(
  (ref, path) => ref.watch(courseFileRepositoryProvider).fetchCover(path),
);

/// Books, recordings and covers. Every method throws an [AppFailure] when it
/// fails.
abstract interface class CourseFileRepository {
  /// Uploads a file of the user's own course and returns its place.
  Future<String> upload(String courseId, ChosenFile file);

  /// The same for a cover, which is a PNG.
  Future<String> uploadCover(String courseId, Uint8List png);

  /// An address where the phone downloads a recording: its page on Google Drive,
  /// or the uploaded file itself for a few minutes.
  Future<Uri> downloadAddress(CourseFile file);

  /// An address that the player inside the app can use for some hours.
  Future<Uri> playAddress(CourseFile file);

  /// Downloads a book, unless it is still on the phone, and returns its path.
  /// [onProgress] gets a share from 0 to 1, or null when the size is unknown.
  Future<String> openBook(
    CourseFile file, {
    void Function(double? share)? onProgress,
  });

  Future<Uint8List> fetchCover(String path);
}

class SupabaseCourseFileRepository implements CourseFileRepository {
  static const _types = {
    'pdf': 'application/pdf',
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'mp4': 'video/mp4',
  };

  /// Larger books would fill the phone.
  static const _maxBookBytes = 300 * 1024 * 1024;

  StorageFileApi get _files =>
      Supabase.instance.client.storage.from('course-files');

  @override
  Future<String> upload(String courseId, ChosenFile file) => _upload(
    '$courseId/${_newId()}.${file.ending}',
    (path) => _files.upload(
      path,
      File(file.path),
      fileOptions: FileOptions(contentType: _types[file.ending]),
    ),
  );

  @override
  Future<String> uploadCover(String courseId, Uint8List png) => _upload(
    '$courseId/${_newId()}.png',
    (path) => _files.uploadBinary(
      path,
      png,
      fileOptions: const FileOptions(contentType: 'image/png'),
    ),
  );

  Future<String> _upload(
    String path,
    Future<String> Function(String path) send,
  ) => guardSupabase(() async {
    try {
      await send(path);
      return path;
    } on StorageException {
      // Too large, no space left for this creator, or the course is locked.
      throw const ValidationFailure(ValidationReason.fileRefused);
    }
    // 50 MB on a slow connection.
  }, timeout: const Duration(minutes: 15));

  @override
  Future<Uri> downloadAddress(CourseFile file) => guardSupabase(() async {
    if (file.drivePage case final page?) return page;
    return Uri.parse(
      await _signed(file.path!, download: DownloadBehavior.withOriginalName),
    );
  });

  @override
  Future<Uri> playAddress(CourseFile file) => guardSupabase(
    () async =>
        file.driveDownload ??
        // The player asks for parts of the file while it plays.
        Uri.parse(await _signed(file.path!, seconds: 6 * 60 * 60)),
  );

  Future<String> _signed(
    String path, {
    DownloadBehavior? download,
    int seconds = 600,
  }) async {
    try {
      return await _files.createSignedUrl(path, seconds, download: download);
    } on StorageException {
      // The course was closed or changed in the meantime.
      throw const PermissionFailure();
    }
  }

  @override
  Future<String> openBook(
    CourseFile file, {
    void Function(double? share)? onProgress,
  }) => guardSupabase(() async {
    final folder = Directory('${(await getTemporaryDirectory()).path}/books');
    await folder.create(recursive: true);
    final name = file.driveId ?? file.path!.split('/').last.split('.').first;
    final target = File('${folder.path}/$name.pdf');
    // ignore: avoid_slow_async_io
    if (await target.exists()) return target.path;

    final address = file.driveDownload ?? Uri.parse(await _signed(file.path!));
    final client = http.Client();
    final part = File('${target.path}.part');
    try {
      final response = await client.send(http.Request('GET', address));
      if (response.statusCode != 200) throw _unreadable;
      final total = response.contentLength;
      final sink = part.openWrite();
      var received = 0;
      try {
        await for (final chunk in response.stream) {
          // Drive answers with a web page when a file is not public.
          if (received == 0 && !_isPdf(chunk)) throw _unreadable;
          received += chunk.length;
          if (received > _maxBookBytes) throw _unreadable;
          sink.add(chunk);
          onProgress?.call(total == null ? null : received / total);
        }
      } finally {
        await sink.close();
      }
      if (received == 0) throw _unreadable;
      await part.rename(target.path);
      return target.path;
    } finally {
      client.close();
    }
  }, timeout: const Duration(minutes: 15));

  static const _unreadable = ValidationFailure(ValidationReason.bookUnreadable);

  /// A PDF starts with "%PDF".
  static bool _isPdf(List<int> bytes) =>
      String.fromCharCodes(bytes.take(1024)).contains('%PDF');

  @override
  Future<Uint8List> fetchCover(String path) => guardSupabase(() async {
    try {
      return await _files.download(path);
    } on StorageException {
      throw const PermissionFailure();
    }
  });

  /// A random UUID, so that nobody can guess the place of a file.
  static String _newId() {
    final random = Random.secure();
    final bytes = List.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = [
      for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
    ].join();
    return [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20),
    ].join('-');
  }
}
