import 'package:coretaqwa/features/courses/domain/group_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const code = 'AbCdEfGhIjKlMnOpQrStUv';

  test('invite links are cleaned', () {
    const links = {
      'https://chat.whatsapp.com/$code': 'https://chat.whatsapp.com/$code',
      ' chat.whatsapp.com/$code?mode=ac_t \n':
          'https://chat.whatsapp.com/$code',
      'http://chat.whatsapp.com/invite/$code/':
          'https://chat.whatsapp.com/$code',
      'https://www.whatsapp.com/channel/0029Va$code':
          'https://whatsapp.com/channel/0029Va$code',
      'https://t.me/+$code': 'https://t.me/+$code',
      'https://telegram.me/joinchat/$code': 'https://t.me/joinchat/$code',
      'T.me/quran_group': 'https://t.me/quran_group',
      'https://t.me/s/quran_group?before=9': 'https://t.me/quran_group',
    };
    for (final MapEntry(key: text, value: link) in links.entries) {
      expect(groupLinkFrom(text), link, reason: text);
    }
  });

  test('other links are refused', () {
    for (final text in [
      '',
      'hello',
      'https://example.com/$code',
      'https://t.me.example.com/quran_group',
      'https://chat.whatsapp.com',
      'https://chat.whatsapp.com/short',
      // Phone numbers of people.
      'https://wa.me/201234567890',
      'https://t.me/+201234567890',
      'https://t.me/abc',
      'https://t.me/%E0%A4%A',
      'ftp://t.me/quran_group',
      'javascript:alert(1)',
    ]) {
      expect(groupLinkFrom(text), isNull, reason: text);
    }
  });

  test('the app of a link', () {
    expect(groupAppOf('https://t.me/quran_group'), GroupApp.telegram);
    expect(groupAppOf('https://chat.whatsapp.com/$code'), GroupApp.whatsApp);
    expect(
      groupAppOf('https://whatsapp.com/channel/0029Va$code'),
      GroupApp.whatsApp,
    );
  });
}
