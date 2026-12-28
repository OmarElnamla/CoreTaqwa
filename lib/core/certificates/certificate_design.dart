import 'dart:convert';
import 'dart:typed_data';

/// A certificate drawn by the app. The names are the ones in the database.
enum CertificateTemplate { classic, modern, night }

/// The font of the learner's name. The names are the ones in the database.
enum CertificateFont {
  plex('IBMPlexSansArabic'),
  amiri('Amiri'),
  kufi('ReemKufi'),
  ruqaa('ArefRuqaa');

  const CertificateFont(this.family);

  final String family;
}

/// How the certificate of a course looks.
class CertificateDesign {
  const CertificateDesign({
    this.template,
    this.picture,
    this.font = CertificateFont.amiri,
    this.nameX = 0.5,
    this.nameY = 0.5,
    this.nameSize = 0.06,
    this.nameColor = 0x1B1B1B,
  }) : assert(
         (template == null) != (picture == null),
         'Either a design of the app or an uploaded picture',
       );

  factory CertificateDesign.fromRow(Map<String, dynamic> row) =>
      CertificateDesign(
        template: switch (row['template']) {
          final String name => CertificateTemplate.values.byName(name),
          _ => null,
        },
        picture: switch (row['picture']) {
          final String picture => base64Decode(picture),
          _ => null,
        },
        font: CertificateFont.values.byName(row['font'] as String),
        nameX: (row['name_x'] as num).toDouble(),
        nameY: (row['name_y'] as num).toDouble(),
        nameSize: (row['name_size'] as num).toDouble(),
        nameColor: int.parse(
          (row['name_color'] as String).substring(1),
          radix: 16,
        ),
      );

  static const minSize = 0.02;
  static const maxSize = 0.15;

  /// Null for an uploaded picture.
  final CertificateTemplate? template;

  /// An uploaded PNG, or null for a design of the app.
  final Uint8List? picture;
  final CertificateFont font;

  /// The middle of the name, as parts of the width and height. The place, size
  /// and color only count for an uploaded picture.
  final double nameX;
  final double nameY;

  /// The font size, as a part of the width.
  final double nameSize;

  /// Red, green and blue, without transparency.
  final int nameColor;

  CertificateDesign copyWith({
    CertificateFont? font,
    double? nameX,
    double? nameY,
    double? nameSize,
    int? nameColor,
  }) => CertificateDesign(
    template: template,
    picture: picture,
    font: font ?? this.font,
    nameX: (nameX ?? this.nameX).clamp(0.05, 0.95),
    nameY: (nameY ?? this.nameY).clamp(0.05, 0.95),
    nameSize: (nameSize ?? this.nameSize).clamp(minSize, maxSize),
    nameColor: nameColor ?? this.nameColor,
  );

  CertificateDesign withTemplate(CertificateTemplate template) =>
      CertificateDesign(
        template: template,
        font: font,
        nameX: nameX,
        nameY: nameY,
        nameSize: nameSize,
        nameColor: nameColor,
      );

  CertificateDesign withPicture(Uint8List picture) => CertificateDesign(
    picture: picture,
    font: font,
    nameX: nameX,
    nameY: nameY,
    nameSize: nameSize,
    nameColor: nameColor,
  );

  Map<String, dynamic> toJson() => {
    if (template case final template?) 'template': template.name,
    if (picture case final picture?) 'picture': base64Encode(picture),
    'font': font.name,
    'name_x': nameX,
    'name_y': nameY,
    'name_size': nameSize,
    'name_color':
        '#${nameColor.toRadixString(16).padLeft(6, '0').toUpperCase()}',
  };
}

/// Width divided by height, read from the start of a PNG file.
double pngAspectRatio(Uint8List png) {
  final header = ByteData.sublistView(png);
  if (header.lengthInBytes < 24) return 1;
  final width = header.getUint32(16);
  final height = header.getUint32(20);
  return width == 0 || height == 0 ? 1 : width / height;
}
