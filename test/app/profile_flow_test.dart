import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/feedback/domain/feedback.dart';
import 'package:coretaqwa/features/moderation/domain/moderation.dart';
import 'package:coretaqwa/features/profile/domain/creator_card.dart';
import 'package:coretaqwa/features/profile/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const member = Registered('member-id', email: 'member@example.com');

  test('a link always starts with https', () {
    expect(OwnProfile.linkFrom(' '), '');
    expect(OwnProfile.linkFrom('example.com/me'), 'https://example.com/me');
    expect(OwnProfile.linkFrom('HTTP://example.com'), 'https://example.com');
    for (final wrong in [
      'hello',
      'two words.com',
      'javascript://example.com',
      'https://user@example.com',
      'https://example.com/${'a' * 200}',
    ]) {
      expect(OwnProfile.linkFrom(wrong), isNull, reason: wrong);
    }
  });

  TestApp signedIn(WidgetTester tester, AppLanguage language) {
    final app = TestApp(tester, language, status: member);
    app.profiles.nicknames['member-id'] = 'amal';
    app.profiles.emails['member-id'] = 'member@example.com';
    return app;
  }

  testInBothLanguages('a user edits the account and shows the email', (
    tester,
    language,
  ) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    await app.start();
    await app.tap(l10n.navProfile);
    expect(find.text(l10n.authEmailHidden), findsOneWidget);
    await app.tap(l10n.accountEdit);
    await app.type(l10n.nicknameTitle, 'amal_2');
    await app.type(l10n.accountBio, 'I love maps');
    await app.type(l10n.accountLink, 'no link');
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.accountLinkInvalid), findsOneWidget);
    await app.type(l10n.accountLink, 'example.com');
    await app.tap(l10n.accountShowEmail);
    app.profiles.nextFailure = const OfflineFailure();
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.accountSaved), findsOneWidget);
    expect(find.text('amal_2'), findsOneWidget);
    expect(find.text(l10n.accountEmailIsShown), findsOneWidget);
    expect(find.text(l10n.authEmailHidden), findsNothing);
    final saved = app.profiles.details['member-id']!;
    expect(saved.link, 'https://example.com');
    expect(saved.showsEmail, isTrue);

    await app.tap(l10n.personMine);
    expect(find.text('I love maps'), findsOneWidget);
    expect(find.text('member@example.com').hitTestable(), findsOneWidget);
    // Nobody reports themselves.
    expect(find.byTooltip(l10n.personOptions), findsNothing);
    await app.tap('example.com');
    expect(app.openedLinks.single.toString(), 'https://example.com');
  });

  testInBothLanguages('changes are not lost by accident', (
    tester,
    language,
  ) async {
    final app = signedIn(tester, language);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.accountEdit);
    await app.type(app.l10n.accountBio, 'Text');
    await app.back();
    await app.tap(app.l10n.unsavedDiscard);
    expect(app.profiles.details, isEmpty);
    expect(find.text(app.l10n.personMine), findsOneWidget);
  });

  testInBothLanguages('a guest opens the page of a creator and reports it', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    final l10n = app.l10n;
    app.courses.courses.addAll(sampleCourses());
    final course = app.courses.courses.firstWhere(
      (course) => course.creatorId == 'badr-id',
    );
    app.profiles
      ..nicknames['badr-id'] = course.creatorNickname
      ..emails['badr-id'] = 'badr@example.com'
      ..cards['badr-id'] = const CreatorCard(learnerCount: 30)
      ..details['badr-id'] = const OwnProfile(nickname: 'x', bio: 'Teacher')
      ..nextPageFailure = const OfflineFailure();
    await app.start();
    await app.tap(course.title);
    await app.tap(l10n.courseBy(course.creatorNickname));
    expect(find.text(l10n.errorOffline), findsOneWidget);
    await app.tap(l10n.commonRetry);
    expect(find.text('Teacher'), findsOneWidget);
    expect(find.text(l10n.rankTeacher(2)).hitTestable(), findsOneWidget);
    // Hidden, because the creator did not choose to show it.
    expect(find.text('badr@example.com'), findsNothing);

    await tester.tap(find.byTooltip(l10n.personOptions));
    await tester.pumpAndSettle();
    await app.tap(l10n.personReport);
    await app.tap(l10n.reportSend);
    expect(app.profiles.reported, ['badr-id']);
    expect(find.text(l10n.reportSent), findsOneWidget);

    await app.tap(course.title);
    expect(find.text(l10n.courseBy(course.creatorNickname)), findsWidgets);
  });

  testInBothLanguages('an admin clears a reported profile', (
    tester,
    language,
  ) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    app.moderation.admin = true;
    app.profiles.nicknames['rude-id'] = 'rude';
    app.profiles.details['rude-id'] = const OwnProfile(
      nickname: 'rude',
      bio: 'Bad words',
    );
    app.moderation.reports.add(
      const Report(
        id: 'r',
        courseId: null,
        courseTitle: null,
        isArabic: false,
        reason: ReportReason.profile,
        details: 'rude',
        profileUserId: 'rude-id',
      ),
    );
    await app.start();
    await app.tap(l10n.navProfile);
    await app.tap(l10n.reportsTitle);
    await app.tap(l10n.personTitle);
    expect(find.text('Bad words'), findsOneWidget);
    await app.back();
    await app.tap(l10n.personClear);
    await app.tap(l10n.personClear);
    expect(find.text(l10n.personCleared), findsOneWidget);
    expect(app.profiles.details, isNot(contains('rude-id')));
    expect(find.text(l10n.reportsEmpty), findsOneWidget);
  });

  testInBothLanguages('feedback reaches the admins', (tester, language) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    app.moderation.admin = true;
    await app.start();
    await app.tap(l10n.navProfile);
    await app.tap(l10n.feedbackTitle);
    await app.tap(l10n.feedbackSend);
    expect(find.text(l10n.feedbackMissing), findsOneWidget);
    await app.tap(l10n.feedbackIdea);
    await app.type(l10n.feedbackText, 'More colors');
    app.feedback.nextFailure = const ValidationFailure(
      ValidationReason.feedbackLimit,
    );
    await app.tap(l10n.feedbackSend);
    expect(find.text(l10n.feedbackLimit), findsOneWidget);
    await app.tap(l10n.feedbackSend);
    expect(find.text(l10n.feedbackSent), findsOneWidget);
    expect(app.feedback.open.single.kind, FeedbackKind.idea);
    // The message covers the lowest rows for a moment.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await app.tap(l10n.feedbackInbox);
    expect(find.text('More colors'), findsOneWidget);
    await app.tap(l10n.feedbackDone);
    expect(find.text(l10n.feedbackEmpty), findsOneWidget);
  });

  testInBothLanguages('guests send feedback but have no admin pages', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    await app.start();
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.feedbackInbox), findsNothing);
    expect(find.text(app.l10n.accountEdit), findsNothing);
    await app.tap(app.l10n.feedbackTitle);
    await app.type(app.l10n.feedbackText, 'Hello');
    await app.tap(app.l10n.feedbackSend);
    expect(app.feedback.open, hasLength(1));
    expect(find.byType(RadioListTile<FeedbackKind>), findsNothing);
  });
}
