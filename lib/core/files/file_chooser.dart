import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_failure.dart';
import 'course_file.dart';

/// Lets the user choose a file with one of [endings], or returns null when they
/// chose none. Tests replace it.
final fileChooserProvider =
    Provider<Future<ChosenFile?> Function(List<String> endings)>(
      (ref) => (endings) async {
        const invalid = ValidationFailure(ValidationReason.fileInvalid);
        final PlatformFile? file;
        try {
          file = await FilePicker.pickFile(
            type: FileType.custom,
            allowedExtensions: endings,
          );
        } on PlatformException {
          throw invalid;
        }
        if (file == null) return null;
        final path = file.path;
        final bytes = await file.length();
        if (path == null || bytes == null || bytes == 0) throw invalid;
        final chosen = ChosenFile(name: file.name, path: path, bytes: bytes);
        // Some file apps on Android ignore the endings.
        if (!endings.contains(chosen.ending)) throw invalid;
        if (bytes > CourseFile.maxBytes) {
          throw const ValidationFailure(ValidationReason.fileTooLarge);
        }
        return chosen;
      },
    );
