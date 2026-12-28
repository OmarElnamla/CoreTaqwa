import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../errors/app_failure.dart';

/// Lets the user choose a picture from the phone and returns it as a small
/// square PNG, or null when they chose none. Tests replace it.
final avatarPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => _pickAvatar,
);

Future<Uint8List?> _pickAvatar() async {
  const invalid = ValidationFailure(ValidationReason.pictureInvalid);
  final XFile? file;
  try {
    file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      requestFullMetadata: false,
    );
  } on PlatformException {
    throw invalid;
  }
  if (file == null) return null;
  return squarePng(await file.readAsBytes());
}

/// Cuts the middle square out of a picture and scales it to [size] pixels.
///
/// Drawing it again also drops hidden data, such as where a photo was taken.
Future<Uint8List> squarePng(Uint8List bytes, {int size = 256}) async {
  final ui.Image image;
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    image = (await codec.getNextFrame()).image;
    codec.dispose();
  } catch (_) {
    // The engine throws plain exceptions for files it cannot read.
    throw const ValidationFailure(ValidationReason.pictureInvalid);
  }
  final side = image.width < image.height ? image.width : image.height;
  final target = ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    // Transparent pictures get a white background.
    ..drawRect(target, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
    ..drawImageRect(
      image,
      ui.Rect.fromLTWH(
        (image.width - side) / 2,
        (image.height - side) / 2,
        side.toDouble(),
        side.toDouble(),
      ),
      target,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final square = await picture.toImage(size, size);
  final png = await square.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  square.dispose();
  return Uint8List.sublistView(png!);
}
