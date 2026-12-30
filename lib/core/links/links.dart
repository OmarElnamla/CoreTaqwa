import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';

/// Every web address the app opens.
abstract final class Links {
  static final youtubeTerms = Uri.parse('https://www.youtube.com/t/terms');
  static final googlePrivacy = Uri.parse(
    'http://www.google.com/policies/privacy',
  );
  static final youtube = Uri.parse('https://www.youtube.com');

  /// A web page that opens the course in the app, or offers the download.
  static Uri course(String courseId) => Uri.https(
    'omarelnamla.github.io',
    '/coretaqwa-app/',
    {'course': courseId},
  );

  static Uri video(String videoId) =>
      Uri.https('www.youtube.com', '/watch', {'v': videoId});
}

/// Opens an address outside the app. Tests replace it.
final linkOpenerProvider = Provider<Future<bool> Function(Uri address)>(
  (ref) =>
      (address) => launchUrl(address, mode: LaunchMode.externalApplication),
);

/// Opens [address], or says that no app on this phone can.
Future<void> openLink(BuildContext context, WidgetRef ref, Uri address) async {
  final messenger = ScaffoldMessenger.of(context);
  final message = AppLocalizations.of(context).linkNotOpened;
  var opened = false;
  try {
    opened = await ref.read(linkOpenerProvider)(address);
  } on PlatformException {
    // No app can open it, for example an email address without an email app.
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(message)));
}
