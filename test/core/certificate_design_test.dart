import 'package:coretaqwa/core/certificates/certificate_design.dart';
import 'package:coretaqwa/core/certificates/certificate_view.dart';
import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/features/certificates/data/certificate_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  test('a design survives the way to the database and back', () {
    final design = CertificateDesign(
      picture: samplePng,
      font: CertificateFont.ruqaa,
      nameX: 0.25,
      nameY: 0.75,
      nameSize: 0.08,
      nameColor: 0x0F4C3A,
    );
    final json = design.toJson();
    expect(json['name_color'], '#0F4C3A');
    expect(json.containsKey('template'), isFalse);
    final read = CertificateDesign.fromRow({...json, 'template': null});
    expect(read.picture, samplePng);
    expect(read.font, CertificateFont.ruqaa);
    expect((read.nameX, read.nameY, read.nameSize), (0.25, 0.75, 0.08));
    expect(read.nameColor, 0x0F4C3A);
  });

  test('the name stays on the picture', () {
    final design = CertificateDesign(picture: samplePng)
        .copyWith(nameX: -3, nameY: 7, nameSize: 1);
    expect((design.nameX, design.nameY), (0.05, 0.95));
    expect(design.nameSize, CertificateDesign.maxSize);
  });

  test('a database row becomes a certificate', () {
    final certificate = certificateFromRow({
      'code': 'ABCDEF012345',
      'name': 'أمل',
      'course_title': 'Course',
      'course_language': 'en',
      'creator_nickname': 'badr',
      'created_at': '2026-12-28T10:00:00Z',
      'design': {
        'template': 'night',
        'picture': null,
        'font': 'amiri',
        'name_x': 0.5,
        'name_y': 0.5,
        'name_size': 0.06,
        'name_color': '#1B1B1B',
      },
    });
    expect(certificate.design.template, CertificateTemplate.night);
    expect(certificate.text.name, 'أمل');
    expect(certificate.code, 'ABCDEF012345');
    expect(certificate.text.isArabic, isFalse);
  });

  testWidgets('a big picture becomes small enough and keeps its shape', (
    tester,
  ) async {
    await tester.runAsync(() async {
      expect(pngAspectRatio(samplePng), 1);
      final small = await smallPng(samplePng);
      expect(pngAspectRatio(small), 1);
      await expectLater(
        smallPng(samplePng, maxBytes: 10),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  for (final template in CertificateTemplate.values) {
    for (final isArabic in [true, false]) {
      testWidgets('${template.name} has room for long texts, $isArabic', (
        tester,
      ) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: CertificateView(
                design: CertificateDesign(template: template),
                text: (
                  name: 'م' * 60,
                  courseTitle: 'word ' * 20,
                  creatorNickname: 'W' * 20,
                  isArabic: isArabic,
                  date: DateTime(2026, 12, 28),
                ),
              ),
            ),
          ),
        );
        // Text that does not fit would be reported as an exception.
        expect(tester.takeException(), isNull);
      });
    }
  }
}
