import 'package:coretaqwa/core/widgets/progress_marker.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/courses/domain/course.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

void main() {
  const course = Course(
    id: 'markers',
    title: 'Markers',
    description: '',
    isArabic: false,
    creatorId: 'amal-id',
    creatorNickname: 'amal',
    sections: [
      Section(
        title: 'Only section',
        lessons: [
          Lesson(id: 'm1', title: 'Done lesson', videoId: 'video-m1'),
          Lesson(id: 'm2', title: 'Next lesson', videoId: 'video-m2'),
          Lesson(id: 'm3', title: 'Final quiz', videoId: null),
        ],
      ),
    ],
  );

  testInBothLanguages('each row says in words what its marker shows', (
    tester,
    language,
  ) async {
    final handle = tester.ensureSemantics();
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    app.courses.courses.add(course);
    app.progress.saved['m1'] = const LessonProgress(
      isStarted: true,
      isWatched: true,
      isCompleted: true,
    );
    await app.start();
    await app.tap('Markers');
    final l10n = app.l10n;

    ProgressMarker markerOf(String title) => tester.widget(
      find.descendant(
        of: find.ancestor(
          of: find.text(title),
          matching: find.byType(ListTile),
        ),
        matching: find.byType(ProgressMarker),
      ),
    );
    String labelOf(String title) => tester
        .getSemantics(
          find.ancestor(of: find.text(title), matching: find.byType(ListTile)),
        )
        .label;

    await tester.scrollUntilVisible(find.text('Final quiz'), 100);
    expect(markerOf('Done lesson').state, MarkerState.done);
    expect(markerOf('Done lesson').shape, MarkerShape.circle);
    expect(markerOf('Next lesson').state, MarkerState.next);
    expect(markerOf('Final quiz').state, MarkerState.todo);
    expect(markerOf('Final quiz').shape, MarkerShape.diamond);

    expect(labelOf('Done lesson'), contains(l10n.lessonCompleted));
    expect(labelOf('Next lesson'), contains(l10n.lessonNext));
    expect(labelOf('Final quiz'), contains(l10n.quizTitle));
    // The marker itself is not read aloud: the words already say it.
    expect(
      find.descendant(
        of: find.byType(ProgressMarker),
        matching: find.byType(ExcludeSemantics),
      ),
      findsAtLeastNWidgets(3),
    );
    handle.dispose();
  });
}
