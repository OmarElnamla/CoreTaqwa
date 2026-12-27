/// The privacy policy or the terms, as text blocks.
///
/// The files in `assets/legal` are the only source: the app shows them and
/// `tool/legal_pages.dart` turns the same files into web pages.
class LegalDocument {
  const LegalDocument(this.blocks);

  /// Reads the simple format of the files: `# ` starts a heading, `- ` a list
  /// item, `[text](address)` alone on a line is a link, and every other line
  /// is a paragraph.
  factory LegalDocument.parse(String text, {required String support}) {
    final blocks = <LegalBlock>[];
    for (final line in text.replaceAll('{support}', support).split('\n')) {
      final content = line.trim();
      if (content.isEmpty) continue;
      if (content.startsWith('# ')) {
        blocks.add(LegalHeading(content.substring(2)));
      } else if (content.startsWith('- ')) {
        blocks.add(LegalItem(content.substring(2)));
      } else if (_link.firstMatch(content) case final match?) {
        blocks.add(LegalLink(match[1]!, Uri.parse(match[2]!)));
      } else {
        blocks.add(LegalParagraph(content));
      }
    }
    return LegalDocument(blocks);
  }

  static final _link = RegExp(r'^\[(.+)\]\((\S+)\)$');

  final List<LegalBlock> blocks;
}

sealed class LegalBlock {
  const LegalBlock(this.text);

  final String text;
}

class LegalHeading extends LegalBlock {
  const LegalHeading(super.text);
}

class LegalParagraph extends LegalBlock {
  const LegalParagraph(super.text);
}

class LegalItem extends LegalBlock {
  const LegalItem(super.text);
}

class LegalLink extends LegalBlock {
  const LegalLink(super.text, this.address);

  final Uri address;
}
