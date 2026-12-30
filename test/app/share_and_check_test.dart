import 'package:coretaqwa/app/routes.dart';
import 'package:coretaqwa/core/certificates/certificate_design.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/certificates/domain/certificate.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// What the phone does when a link opens the app.
Future<void> _openLink(WidgetTester tester, String link) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(
      MethodCall('pushRouteInformation', {'location': link, 'state': null}),
    ),
    (_) {},
  );
  await tester.pumpAndSettle();
}

void main() {
  test('a link opens a course and nothing else', () {
    String? page(String link) => linkedCourse(Uri.parse(link));
    expect(page('coretaqwa://open/home/course/ab-12'), '/home/course/ab-12');
    expect(page('coretaqwa://open/profile/delete-account'), isNull);
    expect(page('coretaqwa://open/home/course/a/report'), isNull);
    expect(page('https://open/home/course/ab-12'), isNull);
    expect(page('coretaqwa://open'), isNull);
  });

  testInBothLanguages('a course is shared and opened from its link', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    final course = app.courses.courses.firstWhere(
      (course) => course.title == 'Flutter basics',
    );
    await _openLink(tester, 'coretaqwa://open/home/course/${course.id}');
    expect(find.text('A course for beginners.'), findsOneWidget);

    await tester.tap(find.byTooltip(app.l10n.shareCourse));
    await tester.pumpAndSettle();
    expect(app.sharedTexts.single, contains('Flutter basics'));
    expect(app.sharedTexts.single, contains('?course=${course.id}'));

    // Back leads to Home, and other links go there too.
    await app.back();
    expect(find.text(app.l10n.navHome), findsWidgets);
    await _openLink(tester, 'coretaqwa://open/profile/delete-account');
    expect(find.text(app.l10n.deleteAccountTitle), findsNothing);
    await _openLink(tester, 'coretaqwa://open/nothing/here');
    expect(find.text(app.l10n.navHome), findsWidgets);
  });

  testInBothLanguages('a link waits until the user is in the app', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    final id = app.courses.courses.last.id;
    await _openLink(tester, 'coretaqwa://open/home/course/$id');
    await app.tap(app.l10n.welcomeGuest);
    expect(find.text(app.l10n.courseTitle), findsOneWidget);
  });

  testInBothLanguages('a certificate can be checked with its code', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.certificates.certificates['c'] = Certificate(
      design: const CertificateDesign(template: CertificateTemplate.classic),
      text: (
        name: 'Amal Test',
        courseTitle: 'Numbers',
        creatorNickname: 'badr',
        isArabic: false,
        date: DateTime(2026, 12, 28),
      ),
      code: 'ABCDEF012345',
    );
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navProfile);
    await app.tap(l10n.checkTitle);
    await app.type(l10n.checkCode, 'abcd-ef01-2345');
    await app.tap(l10n.checkButton);
    expect(find.text('Amal Test'), findsOneWidget);
    expect(find.text(l10n.checkFound), findsOneWidget);

    await app.type(l10n.checkCode, 'abcd-ef01-9999');
    expect(find.text('Amal Test'), findsNothing);
    await app.tap(l10n.checkButton);
    expect(find.text(l10n.checkNotFound), findsOneWidget);
  });

  test('codes are easy to read', () {
    expect(certificateCodeText('ABCDEF012345'), 'ABCD-EF01-2345');
  });
}
