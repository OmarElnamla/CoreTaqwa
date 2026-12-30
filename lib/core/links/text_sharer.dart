import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the phone's share sheet with a text.
/// [origin] is where the button is: an iPad shows the sheet there.
/// Tests replace it.
final textSharerProvider =
    Provider<Future<void> Function(String text, Rect origin)>(
      (ref) =>
          (text, origin) => SharePlus.instance.share(
            ShareParams(text: text, sharePositionOrigin: origin),
          ),
    );
