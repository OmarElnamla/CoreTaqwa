import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/creator_application.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

void main() {
  Future<TestApp> open(
    WidgetTester tester,
    AppLanguage language, {
    bool isAdmin = false,
  }) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.moderation.admin = isAdmin;
    await app.start();
    return app;
  }

  CreatorApplication mine(TestApp app) =>
      app.creator.applications['member-id']!;

  testInBothLanguages('applying, a refusal, and applying again', (
    tester,
    language,
  ) async {
    final app = await open(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.navCreate);
    expect(find.text(l10n.creatorNewCourse), findsNothing);
    await app.tap(l10n.applyStart);
    expect(find.text(l10n.applyPrivate), findsOneWidget);
    await app.type(l10n.applyLink, 'my channel');
    await app.tap(l10n.applySend);
    expect(find.text(l10n.commonMinLength(3)), findsOneWidget);
    expect(find.text(l10n.commonMinLength(10)), findsNWidgets(2));
    expect(find.text(l10n.applyLinkInvalid), findsOneWidget);
    expect(app.creator.applications, isEmpty);

    await app.type(l10n.applyName, 'Badr Example');
    await app.type(l10n.applySubject, 'Reading the Quran');
    await app.type(l10n.applyMotivation, 'I have taught it for years.');
    await app.type(l10n.applyLink, 'youtube.com/@badr');
    app.creator.nextFailure = const OfflineFailure();
    await app.tap(l10n.applySend);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.applySend);
    expect(find.text(l10n.applyWaitingTitle), findsOneWidget);
    expect(mine(app).answers.link, 'https://youtube.com/@badr');

    app.creator.decide(
      'member-id',
      ApplicationStatus.rejected,
      reason: 'Please add a link',
    );
    await app.tap(l10n.applyCheck);
    expect(
      find.text(l10n.creatorRejectionReason('Please add a link')),
      findsOneWidget,
    );
    await app.tap(l10n.applyAgain);
    expect(find.text('Badr Example'), findsOneWidget, reason: 'still there');
    await app.tap(l10n.applySend);
    expect(mine(app).status, ApplicationStatus.pending);

    app.creator.approve('member-id');
    await app.tap(l10n.applyCheck);
    expect(find.text(l10n.creatorNewCourse), findsOneWidget);
  });

  testInBothLanguages('an admin needs no application', (
    tester,
    language,
  ) async {
    final app = await open(tester, language, isAdmin: true);
    await app.tap(app.l10n.navCreate);
    expect(find.text(app.l10n.creatorNewCourse), findsOneWidget);
  });

  testInBothLanguages('an admin approves and refuses', (
    tester,
    language,
  ) async {
    final app = await open(tester, language, isAdmin: true);
    final l10n = app.l10n;
    app.creator.decide('first', ApplicationStatus.pending);
    app.creator.decide('second', ApplicationStatus.pending);
    ApplicationStatus status(String id) => app.creator.applications[id]!.status;
    await app.tap(l10n.navProfile);
    await app.tap(l10n.applicationsTitle);
    expect(find.text('Badr Example'), findsWidgets);
    await tester.tap(find.text(l10n.reviewApprove).first);
    await tester.pumpAndSettle();
    expect(status('first'), ApplicationStatus.approved);
    expect(
      find.text(l10n.applicationApproved('nickname of first')),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // A reason is needed, and it is kept when sending fails.
    await app.tap(l10n.reviewReject);
    await app.tap(l10n.reviewReject);
    expect(find.text(l10n.commonRequired), findsOneWidget);
    await app.type(l10n.applicationReason, 'Too short');
    app.moderation.nextFailure = const OfflineFailure();
    await app.tap(l10n.reviewReject);
    expect(status('second'), ApplicationStatus.pending);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await app.tap(l10n.reviewReject);
    await app.tap(l10n.reviewReject);
    expect(status('second'), ApplicationStatus.rejected);
    expect(app.creator.applications['second']!.rejectionReason, 'Too short');
    expect(find.text(l10n.applicationsEmpty), findsOneWidget);
  });

  testInBothLanguages('an admin cannot approve answers they did not see', (
    tester,
    language,
  ) async {
    final app = await open(tester, language, isAdmin: true);
    final l10n = app.l10n;
    app.creator.decide('member-id', ApplicationStatus.pending);
    await app.tap(l10n.navProfile);
    await app.tap(l10n.applicationsTitle);
    await app.creator.apply(
      const ApplicationAnswers(
        fullName: 'Someone Else',
        subject: 'Something else',
        motivation: 'Another reason.',
      ),
    );
    await app.tap(l10n.reviewApprove);
    expect(find.text(l10n.applicationChanged), findsOneWidget);
    expect(find.text('Someone Else'), findsOneWidget);
    expect(mine(app).status, ApplicationStatus.pending);
  });

  group('webAddress', () {
    const good = {
      'youtube.com/@badr': 'https://youtube.com/@badr',
      ' HTTPS://Example.com/a?b=c ': 'https://example.com/a?b=c',
      'http://example.org': 'http://example.org',
    };
    for (final MapEntry(:key, :value) in good.entries) {
      test('completes "$key"', () => expect(webAddress(key), value));
    }
    for (final text in [
      '',
      'badr',
      'my channel.com',
      'ftp://example.com',
      'javascript:alert(1)',
      'mailto:someone@example.com',
      'https://user:secret@example.com',
      'https://example.com/${'a' * 300}',
    ]) {
      test(
        'refuses "${text.length > 40 ? 'a long address' : text}"',
        () => expect(webAddress(text), isNull),
      );
    }
  });
}
