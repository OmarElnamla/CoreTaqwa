import 'dart:io';

import 'package:coretaqwa/features/settings/domain/legal_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  LegalDocument read(String path) => LegalDocument.parse(
    File(path).readAsStringSync(),
    support: 'help@example.com',
  );

  test('reads headings, items, links and paragraphs', () {
    final blocks = LegalDocument.parse(
      '# Title\r\n\r\nText\n- Item\n[{support}](mailto:{support})\n',
      support: 'a@b.co',
    ).blocks;
    expect(blocks[0], isA<LegalHeading>().having((b) => b.text, '', 'Title'));
    expect(blocks[1], isA<LegalParagraph>().having((b) => b.text, '', 'Text'));
    expect(blocks[2], isA<LegalItem>().having((b) => b.text, '', 'Item'));
    expect(
      blocks[3],
      isA<LegalLink>()
          .having((b) => b.text, '', 'a@b.co')
          .having((b) => b.address, '', Uri.parse('mailto:a@b.co')),
    );
  });

  for (final page in [
    'assets/legal/privacy',
    'assets/legal/terms',
    'tool/legal/delete',
  ]) {
    test('$page says the same in both languages', () {
      final english = read('${page}_en.txt').blocks;
      final arabic = read('${page}_ar.txt').blocks;
      expect(
        [for (final block in arabic) block.runtimeType],
        [for (final block in english) block.runtimeType],
      );
      List<Uri> links(List<LegalBlock> blocks) => [
        for (final block in blocks)
          if (block is LegalLink) block.address,
      ];
      expect(links(arabic), links(english));
      expect(links(english).last.scheme, 'mailto');
      for (final block in [...english, ...arabic]) {
        expect(block.text, isNot(matches(r'[{}\[\]]')));
      }
    });
  }

  test('the policy and terms link what YouTube requires', () {
    Iterable<String> links(String path) =>
        read(path).blocks.whereType<LegalLink>().map((b) => '${b.address}');
    expect(
      links('assets/legal/privacy_en.txt'),
      contains('http://www.google.com/policies/privacy'),
    );
    expect(
      links('assets/legal/terms_en.txt'),
      contains('https://www.youtube.com/t/terms'),
    );
  });
}
