import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/widgets/account_badge.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/profile/domain/creator_card.dart';
import 'package:coretaqwa/features/reviews/domain/review.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const member = Registered('member-id', email: 'member@example.com');

  TestApp signedIn(WidgetTester tester, AppLanguage language) =>
      TestApp(tester, language, status: member)
        ..profiles.nicknames['member-id'] = 'amal';

  testInBothLanguages('an admin trusts an account and takes it back', (
    tester,
    language,
  ) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    app.moderation.admin = true;
    app.profiles.nicknames['badr-id'] = 'badr';
    await app.start();
    await app.tap(l10n.navProfile);
    await app.tap(l10n.trustedTitle);
    expect(find.text(l10n.trustedHelp), findsOneWidget);
    expect(find.text(l10n.trustedEmpty), findsOneWidget);

    // A wrong nickname stays in the field.
    await app.tap(l10n.trustedAdd);
    await app.type(l10n.nicknameTitle, 'bader');
    await app.tap(l10n.trustedGive);
    expect(find.text(l10n.trustedNotFound), findsOneWidget);
    await app.tap(l10n.trustedAdd);
    expect(find.text('bader'), findsOneWidget);
    await app.type(l10n.nicknameTitle, 'badr');
    await app.tap(l10n.trustedGive);
    expect(app.moderation.trusted, ['badr-id']);
    expect(find.text('badr'), findsOneWidget);

    await app.tap(l10n.trustedRemove);
    expect(find.text(l10n.trustedRemoveBody), findsOneWidget);
    await tester.tap(find.text(l10n.trustedRemove).last);
    await tester.pumpAndSettle();
    expect(app.moderation.trusted, isEmpty);
    expect(find.text(l10n.trustedEmpty), findsOneWidget);
  });

  testInBothLanguages('others do not see the page', (tester, language) async {
    final app = signedIn(tester, language);
    await app.start();
    await app.tap(app.l10n.navProfile);
    expect(find.text(app.l10n.trustedTitle), findsNothing);
  });

  testInBothLanguages('badges are next to the names', (tester, language) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    app.moderation.admin = true;
    app.courses.courses.addAll(sampleCourses());
    final course = app.courses.courses.firstWhere(
      (course) => course.creatorId == 'badr-id',
    );
    app.courses.badges['badr-id'] = AccountBadge.trusted;
    app.profiles
      ..nicknames['badr-id'] = course.creatorNickname
      ..cards['badr-id'] = const CreatorCard(badge: AccountBadge.trusted)
      ..cards['member-id'] = const CreatorCard(badge: AccountBadge.admin);
    app.reviews.reviews[course.id] = [
      const CourseReview(
        authorId: 'boss-id',
        nickname: 'boss',
        badge: AccountBadge.admin,
        stars: 5,
        body: 'Good',
      ),
    ];
    await app.start();
    expect(find.text(l10n.badgeTrusted), findsWidgets);
    await app.tap(course.title);
    expect(find.text(l10n.badgeTrusted), findsOneWidget);
    // The course page builds only what is near the screen.
    Future<void> reveal(String text, double step) async {
      await tester.scrollUntilVisible(
        find.text(text),
        step,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    }

    await reveal('boss', 200);
    expect(find.text(l10n.badgeAdmin), findsOneWidget);
    await reveal(l10n.courseBy(course.creatorNickname), -200);

    // From the page of the person, too.
    await app.tap(l10n.courseBy(course.creatorNickname));
    expect(find.text(l10n.badgeTrusted), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.personOptions));
    await tester.pumpAndSettle();
    await app.tap(l10n.trustedRemove);
    app.moderation.nextFailure = const OfflineFailure();
    await app.tap(l10n.trustedRemove);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    expect(find.text(l10n.badgeTrusted), findsOneWidget);
    await tester.tap(find.byTooltip(l10n.personOptions));
    await tester.pumpAndSettle();
    await app.tap(l10n.trustedRemove);
    await app.tap(l10n.trustedRemove);
    expect(find.text(l10n.badgeTrusted), findsNothing);

    // These pages cover the tabs.
    await app.back();
    await app.back();
    await app.tap(l10n.navProfile);
    expect(find.byType(AccountBadgeTag), findsOneWidget);
  });

  testInBothLanguages('a trusted account publishes at once', (
    tester,
    language,
  ) async {
    final app = signedIn(tester, language);
    final l10n = app.l10n;
    app.creator
      ..trusted = true
      ..courses['mine'] = const ManagedCourse(
        id: 'mine',
        creatorId: 'member-id',
        creatorNickname: 'amal',
        status: CourseStatus.draft,
        rejectionReason: null,
        submittedAt: null,
        details: CourseDetails(
          title: 'My course',
          description: '',
          isArabic: false,
        ),
        sections: [
          ManagedSection(
            id: 's',
            title: 'Basics',
            lessons: [
              ManagedLesson(
                id: 'l',
                details: LessonDetails(title: 'Zoo', videoId: 'jNQXAC9IVRw'),
                quiz: [],
              ),
            ],
          ),
        ],
      );
    await app.start();
    // No application form.
    await app.tap(l10n.navCreate);
    await app.tap('My course');
    expect(find.text(l10n.creatorSubmit), findsNothing);
    expect(find.text(l10n.creatorPublishHelp), findsOneWidget);
    await app.tap(l10n.creatorPublish);
    expect(find.text(l10n.creatorPublishedBody), findsOneWidget);
    await app.tap(l10n.creatorReopen);
    expect(find.text(l10n.creatorReopenTrustedBody), findsOneWidget);
  });
}
