import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

const _whatsApp = 'https://chat.whatsapp.com/AbCdEfGhIjKlMnOpQrStUv';

void main() {
  Course course({bool hasGroup = true, String? link}) => Course(
    id: 'c',
    title: 'Group course',
    description: '',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    hasGroup: hasGroup,
    groupLink: link,
    sections: const [
      Section(
        title: 'Section',
        lessons: [Lesson(id: 'l1', title: 'A video', videoId: 'video-1')],
      ),
    ],
  );

  testInBothLanguages('a learner is warned before the group opens', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.courses.courses.add(course(link: _whatsApp));
    await app.start();
    final l10n = app.l10n;
    await app.tap('Group course');

    await app.tap(l10n.groupJoinWhatsApp);
    expect(find.text(l10n.groupLeaveWhatsApp), findsOneWidget);
    await app.tap(l10n.commonCancel);
    expect(app.openedLinks, isEmpty);

    await app.tap(l10n.groupJoinWhatsApp);
    await app.tap(l10n.groupOpen);
    expect(app.openedLinks, [Uri.parse(_whatsApp)]);
  });

  testInBothLanguages('a guest needs an account, and Telegram has its own '
      'warning', (tester, language) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course());
    await app.start();
    final l10n = app.l10n;
    await app.tap('Group course');
    expect(find.text(l10n.groupNeedsAccount), findsOneWidget);
    expect(find.text(l10n.groupJoinWhatsApp), findsNothing);

    // The account keeps the user ID, and the page loads the link by itself.
    app.courses.courses
      ..clear()
      ..add(course(link: 'https://t.me/quran_group'));
    app.auth.emit(const Registered('guest-id', email: 'member@example.com'));
    await tester.pumpAndSettle();
    await app.tap(l10n.groupJoinTelegram);
    expect(find.text(l10n.groupLeaveTelegram), findsOneWidget);
  });

  testWidgets('a course without a group says nothing about one', (
    tester,
  ) async {
    final app = TestApp(
      tester,
      AppLanguage.english,
      status: const Guest('guest-id'),
    );
    app.courses.courses.add(course(hasGroup: false));
    await app.start();
    await app.tap('Group course');
    expect(find.text(app.l10n.groupTitle), findsNothing);
  });

  testInBothLanguages('a creator adds, changes and removes the group', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('member-id', email: 'member@example.com'),
    );
    app.profiles.nicknames['member-id'] = 'member';
    app.creator.approve('member-id');
    app.creator.courses['mine'] = const ManagedCourse(
      id: 'mine',
      creatorId: 'member-id',
      creatorNickname: 'member',
      details: CourseDetails(title: 'My course', isArabic: false),
      status: CourseStatus.draft,
      rejectionReason: null,
      submittedAt: null,
      sections: [],
    );
    await app.start();
    final l10n = app.l10n;
    await app.tap(l10n.navCreate);
    await app.tap('My course');
    expect(find.text(l10n.groupNone), findsOneWidget);

    await app.tap(l10n.groupTitle);
    expect(find.text(l10n.groupRemove), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.groupField),
      'https://wa.me/201234567890',
    );
    await app.tap(l10n.commonSave);
    expect(find.text(l10n.groupInvalid), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, l10n.groupField),
      '$_whatsApp?mode=ac_t',
    );
    await app.tap(l10n.commonSave);
    expect(app.creator.courses['mine']!.groupLink, _whatsApp);
    expect(find.text(_whatsApp), findsOneWidget);

    await app.tap(l10n.groupTitle);
    await app.tap(l10n.groupRemove);
    expect(app.creator.courses['mine']!.groupLink, isNull);
    expect(find.text(l10n.groupNone), findsOneWidget);
  });
}
