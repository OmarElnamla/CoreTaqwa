import 'package:coretaqwa/core/certificates/certificate_design.dart';
import 'package:coretaqwa/core/certificates/certificate_view.dart';
import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const member = Registered('member-id', email: 'member@example.com');

  testInBothLanguages('a creator uploads a design and places the name', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: member);
    app.profiles.nicknames['member-id'] = 'amal';
    app.creator.approve('member-id');
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'My course', isArabic: false),
    );
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap('My course');
    expect(find.text(app.l10n.certificateOff), findsOneWidget);
    await app.tap(app.l10n.certificateTitle);

    // A design of the app needs no place for the name.
    await app.tap(app.l10n.certificateNight);
    expect(find.text(app.l10n.certificateSize), findsNothing);
    await app.tap(app.l10n.certificateOwnPicture);
    await app.tap(app.l10n.certificateFontKufi);
    await app.tap(app.l10n.colorGold);

    final view = find.byType(CertificateView);
    await tester.ensureVisible(view);
    await tester.pumpAndSettle();
    final box = tester.getRect(view);
    final from = box.center;
    final to = box.topLeft + Offset(box.width * 0.3, box.height * 0.8);
    await tester.dragFrom(from, to - from);
    await tester.pumpAndSettle();

    app.certificates.nextFailure = const OfflineFailure();
    await app.tap(app.l10n.certificateSave);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);
    await app.tap(app.l10n.certificateSave);
    expect(find.text(app.l10n.certificateOn), findsOneWidget);
    final saved = app.certificates.designs[id]!;
    expect(saved.picture, samplePng);
    expect(saved.template, isNull);
    expect(saved.font, CertificateFont.kufi);
    expect(saved.nameColor, 0xB8862B);
    expect(saved.nameX, closeTo(0.3, 0.02));
    expect(saved.nameY, closeTo(0.8, 0.02));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await app.tap(app.l10n.certificateTitle);
    await app.tap(app.l10n.certificateRemove);
    await app.tap(app.l10n.certificateRemove);
    expect(find.text(app.l10n.certificateOff), findsOneWidget);
    expect(app.certificates.designs, isEmpty);
  });

  testInBothLanguages('a learner gets a certificate and shares it', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: member);
    final course = sampleCourses().first;
    app.courses.courses.addAll(sampleCourses());
    app.certificates.designs[course.id] = const CertificateDesign(
      template: CertificateTemplate.classic,
    );
    app.certificates.progress[course.id] = (passed: 2, total: 2);
    await app.start();
    await app.tap(course.title);
    await app.tap(app.l10n.certificateGet);

    await app.tap(app.l10n.certificateGet);
    expect(find.text(app.l10n.certificateNameInvalid), findsOneWidget);
    await app.type(app.l10n.certificateName, '  Amal Badr ');
    // Going back to correct the name creates nothing.
    await app.tap(app.l10n.certificateGet);
    await app.tap(app.l10n.commonCancel);
    expect(app.certificates.certificates, isEmpty);
    await app.tap(app.l10n.certificateGet);
    await app.tap(app.l10n.certificateConfirm);
    expect(find.text('Amal Badr'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text(app.l10n.certificateShare));
      for (var i = 0; i < 100 && app.sharedPictures.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await tester.pumpAndSettle();
    expect(app.sharedPictures.single.take(4), [0x89, 0x50, 0x4E, 0x47]);
    expect(pngAspectRatio(app.sharedPictures.single), closeTo(1.4, 0.01));

    await app.back();
    expect(find.text(app.l10n.certificateOpen), findsOneWidget);
    await app.back();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.certificatesTitle);
    await app.tap('title of ${course.id}');
    expect(find.text('Amal Badr'), findsOneWidget);
  });

  testInBothLanguages('what is missing for a certificate is shown', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    final course = sampleCourses().first;
    app.courses.courses.addAll(sampleCourses());
    await app.start();
    await app.tap(course.title);
    expect(find.text(app.l10n.certificateTitle), findsNothing);
    await app.back();

    app.certificates.progress[course.id] = (passed: 1, total: 2);
    await app.tap(course.title);
    expect(find.text(app.l10n.certificateProgress(1, 2)), findsOneWidget);
    await app.back();

    app.certificates.progress[course.id] = (passed: 2, total: 2);
    await app.tap(course.title);
    expect(find.text(app.l10n.certificateNeedsAccount), findsOneWidget);
    await app.tap(app.l10n.authCreateAccount);
    expect(find.text(app.l10n.authEmail), findsWidgets);
  });

  testInBothLanguages('an admin sees the certificate in the review', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('admin-id', email: 'admin@example.com'),
    );
    app.profiles.nicknames['admin-id'] = 'boss';
    app.moderation.admin = true;
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'Waiting course', isArabic: false),
    );
    await app.certificates.saveDesign(
      id,
      CertificateDesign(picture: samplePng),
    );
    app.creator.replace(id, status: CourseStatus.pendingReview);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.reviewQueue);
    await app.tap('Waiting course');
    await tester.ensureVisible(find.byType(CertificateView));
    expect(find.text(app.l10n.certificateSampleName), findsOneWidget);
  });
}
