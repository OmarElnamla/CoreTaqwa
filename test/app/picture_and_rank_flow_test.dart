import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/core/widgets/avatar.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/creator/domain/managed_course.dart';
import 'package:coretaqwa/features/profile/domain/creator_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

void main() {
  const member = Registered('member-id', email: 'member@example.com');

  testInBothLanguages('a user adds, keeps and removes a picture', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: member);
    app.profiles.nicknames['member-id'] = 'amal';
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.accountEdit);
    Avatar avatar() => tester.widget<Avatar>(find.byType(Avatar).first);
    expect(avatar().picture, isNull);

    // Closing the gallery without a choice changes nothing.
    app.avatar = null;
    await app.tap(app.l10n.pictureTitle);
    expect(find.text(app.l10n.pictureSaved), findsNothing);
    expect(app.crops, isEmpty);
    app.avatar = samplePng;

    // Nor does closing the page that adjusts the picture.
    app.acceptsCrop = false;
    await app.tap(app.l10n.pictureTitle);
    expect(app.crops, [CropShape.avatar]);
    expect(avatar().picture, isNull);
    app.acceptsCrop = true;

    app.profiles.nextFailure = const OfflineFailure();
    await app.tap(app.l10n.pictureTitle);
    expect(find.text(app.l10n.errorOffline), findsOneWidget);

    await app.tap(app.l10n.pictureTitle);
    expect(find.text(app.l10n.pictureSaved), findsOneWidget);
    expect(avatar().picture, samplePng);

    // The message covers the row for a moment.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await app.tap(app.l10n.pictureTitle);
    await app.tap(app.l10n.pictureRemove);
    expect(avatar().picture, isNull);
    // Someone who makes no courses has no rank.
    expect(find.text(app.l10n.rankNote), findsNothing);
  });

  testInBothLanguages('learners see the picture and rank of a creator', (
    tester,
    language,
  ) async {
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.addAll(sampleCourses());
    app.profiles.cards['badr-id'] = CreatorCard(
      picture: samplePng,
      learnerCount: 30,
    );
    await app.start();
    await app.tap('أساسيات البرمجة');
    expect(find.text(app.l10n.rankTeacher(2)), findsOneWidget);
    expect(find.text(app.l10n.learnerCount(30)), findsOneWidget);
    expect(tester.widget<Avatar>(find.byType(Avatar).last).picture, samplePng);
  });

  testInBothLanguages('an admin sees the own rank and removes a picture', (
    tester,
    language,
  ) async {
    final app = TestApp(
      tester,
      language,
      status: const Registered('admin-id', email: 'admin@example.com'),
    );
    app.profiles.nicknames['admin-id'] = 'boss';
    app.profiles.cards['admin-id'] = const CreatorCard(learnerCount: 40);
    app.moderation.admin = true;
    final id = await app.creator.createCourse(
      const CourseDetails(title: 'Waiting course', isArabic: false),
    );
    await app.creator.addSection(id, 'Section');
    await app.creator.addLesson(
      app.creator.courses[id]!.sections.single.id,
      const LessonDetails(title: 'Lesson one', videoId: 'jNQXAC9IVRw'),
    );
    await app.creator.submit(id);
    final creatorId = app.creator.courses[id]!.creatorId;
    app.profiles.setPicture(creatorId, samplePng);
    await app.start();
    await app.tap(app.l10n.navProfile);
    expect(
      find.text(app.l10n.rankTitle(app.l10n.rankTeacher(2))),
      findsOneWidget,
    );
    expect(
      find.text(
        app.l10n.rankNext(app.l10n.rankTeacher(3), app.l10n.learnerCount(50)),
      ),
      findsOneWidget,
    );

    await app.tap(app.l10n.reviewQueue);
    await app.tap('Waiting course');
    await app.tap(app.l10n.pictureRemove);
    await app.tap(app.l10n.pictureRemove);
    expect(find.text(app.l10n.pictureRemoved), findsOneWidget);
    expect(app.profiles.cards[creatorId]!.picture, isNull);
    expect(find.text(app.l10n.pictureRemove), findsNothing);
  });
}
