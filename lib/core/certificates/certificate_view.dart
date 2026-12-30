import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import 'certificate_design.dart';

/// What is written on a certificate.
typedef CertificateText = ({
  String name,
  String courseTitle,
  String creatorNickname,
  bool isArabic,
  DateTime date,
});

/// Draws a certificate. It is always laid out 1000 wide and then scaled, so it
/// looks the same on every phone and in the shared picture. The language is
/// the one of the course, not of the app.
class CertificateView extends StatelessWidget {
  const CertificateView({
    required this.design,
    required this.text,
    this.pictureKey,
    this.code,
    super.key,
  });

  static const width = 1000.0;

  final CertificateDesign design;
  final CertificateText text;

  /// Written small in the corner. Null in the preview of a design.
  final String? code;

  /// Marks what [RenderRepaintBoundary.toImage] turns into a picture.
  final GlobalKey? pictureKey;

  static double aspectRatioOf(CertificateDesign design) =>
      switch (design.picture) {
        final picture? => pngAspectRatio(picture),
        _ => 1.4,
      };

  @override
  Widget build(BuildContext context) {
    final aspectRatio = aspectRatioOf(design);
    final height = width / aspectRatio;
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: FittedBox(
        child: RepaintBoundary(
          key: pictureKey,
          child: SizedBox(
            width: width,
            height: height,
            child: MediaQuery.withNoTextScaling(
              child: Directionality(
                textDirection: text.isArabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (design.picture == null)
                      _AppDesign(design: design, text: text)
                    else
                      _Uploaded(design: design, text: text, height: height),
                    if (code case final code?) _Code(code),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Black on white, so that it can be read on every design.
class _Code extends StatelessWidget {
  const _Code(this.code);

  final String code;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text(
          'TaqwaCore  $code',
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontFamily: 'IBMPlexSansArabic',
            fontSize: 16,
            color: Colors.black,
          ),
        ),
      ),
    ),
  );
}

class _Uploaded extends StatelessWidget {
  const _Uploaded({
    required this.design,
    required this.text,
    required this.height,
  });

  final CertificateDesign design;
  final CertificateText text;
  final double height;

  @override
  Widget build(BuildContext context) {
    const width = CertificateView.width;
    final size = design.nameSize * width;
    final toEdge = design.nameX < 0.5 ? design.nameX : 1 - design.nameX;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          design.picture!,
          fit: BoxFit.fill,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
        // A place on the picture, so it does not depend on the language.
        Positioned.fromRect(
          rect: Rect.fromCenter(
            center: Offset(design.nameX * width, design.nameY * height),
            width: toEdge * 2 * width,
            height: size * 2,
          ),
          child: _Name(
            text.name,
            font: design.font,
            size: size,
            color: Color(0xFF000000 | design.nameColor),
          ),
        ),
      ],
    );
  }
}

/// One line. A long name becomes smaller instead of being cut.
class _Name extends StatelessWidget {
  const _Name(
    this.name, {
    required this.font,
    required this.size,
    required this.color,
    this.alignment = Alignment.center,
  });

  final String name;
  final CertificateFont font;
  final double size;
  final Color color;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(
      name,
      maxLines: 1,
      // The direction of the name itself, whatever the course language.
      textDirection: _isArabic(name) ? TextDirection.rtl : TextDirection.ltr,
      style: TextStyle(
        fontFamily: font.family,
        fontFamilyFallback: const ['IBMPlexSansArabic'],
        fontWeight: FontWeight.w700,
        fontSize: size,
        height: 1.6,
        color: color,
      ),
    ),
  );

  static bool _isArabic(String text) => RegExp('[؀-ۿ]').hasMatch(text);
}

class _AppDesign extends StatelessWidget {
  const _AppDesign({required this.design, required this.text});

  static const _green = Color(0xFF0F4C3A);
  static const _gold = Color(0xFFB8862B);
  static const _ivory = Color(0xFFFBF7EC);
  static const _ink = Color(0xFF26302C);

  final CertificateDesign design;
  final CertificateText text;

  @override
  Widget build(BuildContext context) => switch (design.template!) {
    CertificateTemplate.classic => DecoratedBox(
      decoration: BoxDecoration(
        color: _ivory,
        border: Border.all(color: _green, width: 18),
      ),
      child: _innerFrame(_gold, _words(title: _green, body: _ink, line: _gold)),
    ),
    CertificateTemplate.night => DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFF0B3529),
        border: Border.all(color: _gold, width: 10),
      ),
      child: _innerFrame(
        const Color(0xFFE3C27A),
        _words(
          title: const Color(0xFFE3C27A),
          body: _ivory,
          line: const Color(0xFFE3C27A),
        ),
      ),
    ),
    CertificateTemplate.modern => ColoredBox(
      color: Colors.white,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ColoredBox(color: _green, child: SizedBox(width: 90)),
          const ColoredBox(color: _gold, child: SizedBox(width: 14)),
          Expanded(
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(60, 50, 60, 50),
              child: _words(
                title: _green,
                body: _ink,
                line: _gold,
                isCentered: false,
              ),
            ),
          ),
        ],
      ),
    ),
  };

  Widget _innerFrame(Color color, Widget child) => Padding(
    padding: const EdgeInsets.all(30),
    child: DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: color, width: 3)),
      child: Padding(padding: const EdgeInsets.all(36), child: child),
    ),
  );

  Widget _words({
    required Color title,
    required Color body,
    required Color line,
    bool isCentered = true,
  }) {
    final l10n = lookupAppLocalizations(Locale(text.isArabic ? 'ar' : 'en'));
    final align = isCentered ? TextAlign.center : TextAlign.start;
    final alignment = isCentered
        ? AlignmentDirectional.center
        : AlignmentDirectional.centerStart;
    TextStyle style(double size, Color color, [FontWeight? weight]) =>
        TextStyle(
          fontFamily: CertificateFont.plex.family,
          fontSize: size,
          height: 1.5,
          color: color,
          fontWeight: weight,
        );
    final day = text.date.toLocal();
    String two(int number) => '$number'.padLeft(2, '0');
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: isCentered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Text(
          l10n.certificateHeading,
          textAlign: align,
          style: style(52, title, FontWeight.w700),
        ),
        Text(l10n.certificateGivenTo, textAlign: align, style: style(25, body)),
        SizedBox(
          height: 110,
          width: double.infinity,
          child: _Name(
            text.name,
            font: design.font,
            size: 66,
            color: title,
            alignment: alignment,
          ),
        ),
        ColoredBox(color: line, child: const SizedBox(width: 320, height: 3)),
        Text(l10n.certificateFor, textAlign: align, style: style(25, body)),
        SizedBox(
          height: 96,
          width: double.infinity,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: Text(
                text.courseTitle,
                textAlign: align,
                style: style(32, body, FontWeight.w600),
              ),
            ),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 20,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    l10n.courseBy(text.creatorNickname),
                    style: style(20, body),
                  ),
                ),
              ),
              Text(
                '${day.year}-${two(day.month)}-${two(day.day)}',
                textDirection: TextDirection.ltr,
                style: style(20, body),
              ),
              Text(l10n.appName, style: style(20, title, FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }
}
