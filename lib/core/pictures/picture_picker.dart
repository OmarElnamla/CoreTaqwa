import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../errors/app_failure.dart';
import 'crop_screen.dart';

/// What a picture is for. It decides the frame and the size of the file.
enum CropShape {
  /// Shown in a circle.
  avatar(1, 256),
  cover(16 / 9, 1280);

  const CropShape(this.aspectRatio, this.width);

  final double aspectRatio;

  /// In pixels.
  final int width;
}

/// The part of a picture to keep, after `turns` quarter turns to the right.
typedef PictureCrop = ({ui.Rect source, int turns});

/// Lets the user choose a picture from the phone, or returns null when they
/// chose none. Tests replace it.
final avatarPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) =>
      () => _pick(_cropSide),
);

/// Large enough to zoom in.
const _cropSide = 2048.0;

/// Lets the user move, zoom and turn a picture, and returns the part inside
/// the frame as a PNG, or null when they closed the page. Tests replace it.
final pictureCropperProvider =
    Provider<Future<Uint8List?> Function(BuildContext, Uint8List, CropShape)>(
      (ref) => _crop,
    );

Future<Uint8List?> _crop(
  BuildContext context,
  Uint8List bytes,
  CropShape shape,
) async {
  final image = await _decode(bytes);
  try {
    if (!context.mounted) return null;
    final route = MaterialPageRoute<PictureCrop>(
      fullscreenDialog: true,
      builder: (_) => CropScreen(image: image, shape: shape),
    );
    final crop = await Navigator.of(context, rootNavigator: true).push(route);
    if (crop == null) {
      // The page still shows the picture while it closes.
      await route.completed;
      return null;
    }
    final png = await cropPng(image, crop, shape);
    await route.completed;
    return png;
  } finally {
    image.dispose();
  }
}

/// The same for a certificate, which keeps its shape. Tests replace it.
final certificatePickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final bytes = await _pick(1600);
    return bytes == null ? null : smallPng(bytes);
  },
);

/// The same for the cover of a course. Tests replace it.
final coverPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) =>
      () => _pick(_cropSide),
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

/// The size of a picture after quarter turns.
ui.Size turnedSize(ui.Image image, int turns) => turns.isEven
    ? ui.Size(image.width.toDouble(), image.height.toDouble())
    : ui.Size(image.height.toDouble(), image.width.toDouble());

/// Draws [image] so that the chosen part fills [frame]. The rest of the picture
/// is drawn around it.
void paintCrop(
  ui.Canvas canvas,
  ui.Image image,
  PictureCrop crop,
  ui.Rect frame,
) {
  final size = turnedSize(image, crop.turns);
  final offset = size.center(ui.Offset.zero) - crop.source.center;
  canvas
    ..save()
    ..translate(frame.center.dx, frame.center.dy)
    ..scale(frame.width / crop.source.width)
    ..translate(offset.dx, offset.dy)
    ..rotate(crop.turns * pi / 2)
    ..drawImage(
      image,
      ui.Offset(-image.width / 2, -image.height / 2),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    )
    ..restore();
}

/// The chosen part as a small PNG.
Future<Uint8List> cropPng(
  ui.Image image,
  PictureCrop crop,
  CropShape shape,
) async {
  for (final width in {shape.width, shape.width * 3 ~/ 4, shape.width ~/ 2}) {
    final png = await _toPng(
      width,
      (width / shape.aspectRatio).round(),
      (canvas, target) => paintCrop(canvas, image, crop, target),
    );
    if (png.length <= maxCertificateBytes) return png;
  }
  throw _invalid;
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

Future<Uint8List> _draw(
  ui.Image image,
  ui.Rect source,
  int width,
  int height,
) => _toPng(
  width,
  height,
  (canvas, target) => canvas.drawImageRect(
    image,
    source,
    target,
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  ),
);

/// Drawing a picture again also drops hidden data, such as where a photo was
/// taken.
Future<Uint8List> _toPng(
  int width,
  int height,
  void Function(ui.Canvas canvas, ui.Rect target) paint,
) async {
  final target = ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)
    // Transparent pictures get a white background.
    ..drawRect(target, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  paint(canvas, target);
  final picture = recorder.endRecording();
  final drawn = await picture.toImage(width, height);
  final png = await drawn.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  drawn.dispose();
  return Uint8List.sublistView(png!);
}
