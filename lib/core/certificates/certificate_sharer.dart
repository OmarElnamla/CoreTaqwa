import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'certificate_view.dart';

/// Opens the phone's share sheet, which can also save the picture.
/// [origin] is where the button is: an iPad shows the sheet there.
/// Tests replace it.
final certificateSharerProvider =
    Provider<Future<void> Function(Uint8List png, Rect origin)>(
      (ref) =>
          (png, origin) => SharePlus.instance.share(
            ShareParams(
              files: [XFile.fromData(png, mimeType: 'image/png')],
              fileNameOverrides: ['certificate.png'],
              sharePositionOrigin: origin,
            ),
          ),
    );

/// The certificate on the screen as a picture, 2000 pixels wide.
Future<Uint8List> certificatePng(RenderRepaintBoundary boundary) async {
  final image = await boundary.toImage(
    pixelRatio: 2000 / CertificateView.width,
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return Uint8List.sublistView(png!);
}
