enum GroupApp { whatsApp, telegram }

/// Which app opens a link from [groupLinkFrom].
GroupApp groupAppOf(String link) =>
    link.startsWith('https://t.me/') ? GroupApp.telegram : GroupApp.whatsApp;

final _code = RegExp(r'^[A-Za-z0-9_-]{10,64}$');
final _telegramName = RegExp(r'^[A-Za-z][A-Za-z0-9_]{3,31}$');
final _digits = RegExp(r'^[0-9]+$');

/// Finds the invite link to a WhatsApp group or channel, or to Telegram, and
/// returns it without extra parameters. Null when [text] is something else.
///
/// The database accepts exactly the links that this returns.
String? groupLinkFrom(String text) {
  final link = text.trim();
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
    return null;
  }
  final List<String> segments;
  try {
    segments = uri.pathSegments.where((part) => part.isNotEmpty).toList();
  } on FormatException {
    // Broken % codes in the link.
    return null;
  }
  switch (uri.host.toLowerCase()) {
    case 'chat.whatsapp.com':
      return switch (segments) {
        [final code] || ['invite', final code] when _code.hasMatch(code) =>
          'https://chat.whatsapp.com/$code',
        _ => null,
      };
    case 'whatsapp.com' || 'www.whatsapp.com':
      return switch (segments) {
        ['channel', final code, ...] when _code.hasMatch(code) =>
          'https://whatsapp.com/channel/$code',
        _ => null,
      };
    case 't.me' || 'telegram.me' || 'www.t.me':
      return switch (segments) {
        ['joinchat', final code] when _code.hasMatch(code) =>
          'https://t.me/joinchat/$code',
        // Only digits after the plus are the phone number of a person.
        [final code]
            when code.startsWith('+') &&
                _code.hasMatch(code.substring(1)) &&
                !_digits.hasMatch(code.substring(1)) =>
          'https://t.me/$code',
        [final name] || ['s', final name] when _telegramName.hasMatch(name) =>
          'https://t.me/$name',
        _ => null,
      };
    default:
      return null;
  }
}
