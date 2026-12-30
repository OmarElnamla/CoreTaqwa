import 'dart:convert';
import 'dart:io';

import 'package:coretaqwa/features/settings/domain/legal_document.dart';

const _pages = {
  'privacy': (
    folder: 'assets/legal',
    en: 'TaqwaCore privacy policy',
    ar: 'سياسة خصوصية TaqwaCore',
  ),
  'terms': (
    folder: 'assets/legal',
    en: 'TaqwaCore terms of use',
    ar: 'شروط استخدام TaqwaCore',
  ),
  'delete': (
    folder: 'tool/legal',
    en: 'Delete your TaqwaCore account',
    ar: 'حذف حسابك في TaqwaCore',
  ),
};

/// Writes the public web pages to `build/legal`:
///
///     dart run tool/legal_pages.dart support@your-address.com
void main(List<String> arguments) {
  if (arguments.length != 1 ||
      !RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)+$').hasMatch(arguments.single)) {
    stderr.writeln('Give the public support address as the only argument.');
    exitCode = 64;
    return;
  }
  final target = Directory('build/legal')..createSync(recursive: true);
  for (final MapEntry(key: name, value: page) in _pages.entries) {
    String body(String language) => _html(
      LegalDocument.parse(
        File('${page.folder}/${name}_$language.txt').readAsStringSync(),
        support: arguments.single,
      ),
    );
    File('${target.path}/$name.html').writeAsStringSync('''
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${page.en}</title>
<style>
:root { color-scheme: light dark; }
body { max-width: 42rem; margin: 0 auto; padding: 1.5rem; font: 1rem/1.6 system-ui, sans-serif; }
a { display: inline-block; padding: .4rem 0; }
nav a { margin-inline-end: 1.5rem; }
article + article { margin-top: 3rem; border-top: 1px solid; }
</style>
</head>
<body>
<nav><a href="#ar" lang="ar">العربية</a><a href="#en">English</a></nav>
<article id="en">
<h1>${page.en}</h1>
${body('en')}
</article>
<article id="ar" lang="ar" dir="rtl">
<h1>${page.ar}</h1>
${body('ar')}
</article>
</body>
</html>
''');
    stdout.writeln('${target.path}/$name.html');
  }
}

String _html(LegalDocument document) {
  final html = StringBuffer();
  var inList = false;
  for (final block in document.blocks) {
    final isItem = block is LegalItem;
    if (isItem != inList) html.writeln(isItem ? '<ul>' : '</ul>');
    inList = isItem;
    final text = const HtmlEscape().convert(block.text);
    html.writeln(switch (block) {
      LegalHeading() => '<h2>$text</h2>',
      LegalParagraph() => '<p>$text</p>',
      LegalItem() => '<li>$text</li>',
      LegalLink(:final address) =>
        '<p><a href="${const HtmlEscape().convert('$address')}">$text</a></p>',
    });
  }
  if (inList) html.writeln('</ul>');
  return html.toString().trimRight();
}
