import 'package:coretaqwa/core/links/links.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/widgets/youtube_logo.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const _guest = Guest('guest-id');

void main() {
  /// The texts are real files, which only load outside the fake clock.
  Future<void> openText(TestApp app, String title) async {
    await app.tester.runAsync(() async {
      await app.tester.tap(find.text(title));
      await app.tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await app.tester.pumpAndSettle();
  }

  testInBothLanguages('a new user can read the policy and terms first', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language);
    await app.start(onboardingDone: false);
    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.commonNext);
    await app.tap(app.l10n.onboardingConsent);

    await openText(app, app.l10n.legalPrivacy);
    final isArabic = language == AppLanguage.arabic;
    expect(find.text(isArabic ? 'باختصار' : 'In short'), findsOneWidget);
    await app.tap(isArabic ? 'سياسة خصوصية Google' : 'Google Privacy Policy');
    expect(app.openedLinks, [Links.googlePrivacy]);

    await app.back();
    await openText(app, app.l10n.legalTerms);
    await app.tap(isArabic ? 'شروط خدمة YouTube' : 'YouTube Terms of Service');
    expect(app.openedLinks.last, Links.youtubeTerms);
    expect(app.auth.calls, isNot(contains('startGuest')));
  });

  testInBothLanguages('the about page shows links, licenses and version', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.legalTitle);
    expect(find.text('1.0.0 (1)'), findsOneWidget);

    await app.tap(app.l10n.legalYouTubeTerms);
    await app.tap(app.l10n.legalGooglePrivacy);
    expect(app.openedLinks, [Links.youtubeTerms, Links.googlePrivacy]);

    app.canOpenLinks = false;
    await tester.ensureVisible(find.byType(YouTubeLogo));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(YouTubeLogo));
    await tester.pumpAndSettle();
    expect(app.openedLinks.last, Links.youtube);
    expect(find.text(app.l10n.linkNotOpened), findsOneWidget);
    expect(find.bySemanticsLabel(app.l10n.youtubeLogoLabel), findsOneWidget);
  });

  testInBothLanguages('legal pages survive 200% text size', (
    tester,
    language,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp(tester, language, status: _guest);
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.legalTitle);
    await openText(app, app.l10n.legalPrivacy);
    expect(find.byType(TextButton), findsNWidgets(2));
  });

  testInBothLanguages('a creator can read the terms without losing text', (
    tester,
    language,
  ) async {
    const member = Registered('member-id', email: 'member@example.com');
    final app = TestApp(tester, language, status: member);
    app.profiles.nicknames['member-id'] = 'Member';
    app.creator.approve('member-id');
    await app.start();
    await app.tap(app.l10n.navCreate);
    await app.tap(app.l10n.creatorNewCourse);
    await app.type(app.l10n.creatorTitle, 'My course');
    expect(find.text(app.l10n.creatorTermsIntro), findsOneWidget);
    await tester.ensureVisible(find.text(app.l10n.creatorTermsRead));
    await tester.pumpAndSettle();
    await openText(app, app.l10n.creatorTermsRead);
    expect(find.widgetWithText(AppBar, app.l10n.legalTerms), findsOneWidget);

    await app.back();
    expect(find.text('My course'), findsOneWidget);
  });
}
