import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../errors/app_failure.dart';

/// Lets the user choose a picture from the phone and returns it as a small
/// square PNG, or null when they chose none. Tests replace it.
final avatarPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final bytes = await _pick(1024);
    return bytes == null ? null : squarePng(bytes);
  },
);

/// The same for a certificate, which keeps its shape. Tests replace it.
final certificatePickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final bytes = await _pick(1600);
    return bytes == null ? null : smallPng(bytes);
  },
);

/// The same for the cover of a course. Tests replace it.
final coverPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final bytes = await _pick(1280);
    return bytes == null ? null : smallPng(bytes);
  },
);

/// The server refuses certificate pictures above this size.
const maxCertificateBytes = 1500000;

const _invalid = ValidationFailure(ValidationReason.pictureInvalid);

Future<Uint8List?> _pick(double maxSide) async {
  try {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: maxSide,
      maxHeight: maxSide,
      requestFullMetadata: false,
    );
    return await file?.readAsBytes();
  } on PlatformException {
    throw _invalid;
  }
}

/// Cuts the middle square out of a picture and scales it to [size] pixels.
Future<Uint8List> squarePng(Uint8List bytes, {int size = 256}) async {
  final image = await _decode(bytes);
  final side = image.width < image.height ? image.width : image.height;
  try {
    return await _draw(
      image,
      ui.Rect.fromLTWH(
        (image.width - side) / 2,
        (image.height - side) / 2,
        side.toDouble(),
        side.toDouble(),
      ),
      size,
      size,
    );
  } finally {
    image.dispose();
  }
}

/// Makes a picture smaller until its file has at most [maxBytes].
Future<Uint8List> smallPng(
  Uint8List bytes, {
  int maxBytes = maxCertificateBytes,
}) async {
  final image = await _decode(bytes);
  try {
    final longest = image.width > image.height ? image.width : image.height;
    // Very long and thin pictures leave no room for a name.
    final shortest = image.width + image.height - longest;
    if (longest > shortest * 3) throw _invalid;
    for (final side in [1600, 1280, 1024, 800, 640, 480]) {
      final scale = side >= longest ? 1.0 : side / longest;
      final png = await _draw(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        (image.width * scale).round(),
        (image.height * scale).round(),
      );
      if (png.length <= maxBytes) return png;
    }
    throw _invalid;
  } finally {
    image.dispose();
  }
}

Future<ui.Image> _decode(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  } catch (_) {
    // The engine throws plain exceptions for files it cannot read.
    throw _invalid;
  }
}

/// Drawing a picture again also drops hidden data, such as where a photo was
/// taken.
Future<Uint8List> _draw(
  ui.Image image,
  ui.Rect source,
  int width,
  int height,
) async {
  final target = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    // Transparent pictures get a white background.
    ..drawRect(target, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
    ..drawImageRect(
      image,
      source,
      target,
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  final picture = recorder.endRecording();
  final drawn = await picture.toImage(width, height);
  final png = await drawn.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  drawn.dispose();
  return Uint8List.sublistView(png!);
}
