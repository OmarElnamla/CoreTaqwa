import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/core/ranks/rank.dart';
import 'package:coretaqwa/features/profile/data/profile_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/pump_app.dart';

void main() {
  test('ranks start at the promised numbers of learners', () {
    (RankTitle, int) at(int learners) {
      final rank = Rank.of(learners);
      return (rank.title, rank.level);
    }

    expect(at(0), (RankTitle.newCreator, 0));
    expect(at(9), (RankTitle.newCreator, 0));
    expect(at(10), (RankTitle.teacher, 1));
    expect(at(25), (RankTitle.teacher, 2));
    expect(at(99), (RankTitle.teacher, 3));
    expect(at(100), (RankTitle.professor, 1));
    expect(at(999), (RankTitle.professor, 3));
    expect(at(1000), (RankTitle.scholar, 1));
    expect(at(1000000), (RankTitle.scholar, 3));
    expect(Rank.after(9)!.learners, 10);
    expect(Rank.after(10)!.learners, 25);
    expect(Rank.after(5000), isNull);
  });

  test('a creator card with and without a picture', () {
    final card = creatorCardFromRow({
      'picture': base64Encode(samplePng),
      'learner_count': 12,
    });
    expect(card.picture, samplePng);
    expect(card.learnerCount, 12);
    expect(
      creatorCardFromRow({'picture': null, 'learner_count': 0}).picture,
      isNull,
    );
  });

  testWidgets('a wide picture becomes a square with its middle', (
    tester,
  ) async {
    await tester.runAsync(() async {
      // Red, with a blue square in the middle.
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder)
        ..drawColor(const ui.Color(0xFFFF0000), ui.BlendMode.src)
        ..drawRect(
          const ui.Rect.fromLTWH(100, 0, 100, 100),
          ui.Paint()..color = const ui.Color(0xFF0000FF),
        );
      final wide = await recorder.endRecording().toImage(300, 100);
      final bytes = await wide.toByteData(format: ui.ImageByteFormat.png);

      final square = await squarePng(Uint8List.sublistView(bytes!));
      final codec = await ui.instantiateImageCodec(square);
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (256, 256));
      final pixels = (await image.toByteData())!.buffer.asUint8List();
      for (final x in [2, 128, 253]) {
        final start = (128 * 256 + x) * 4;
        expect(pixels.sublist(start, start + 4), [0, 0, 255, 255]);
      }
    });
  });

  testWidgets('a file that is no picture is refused', (tester) async {
    await tester.runAsync(
      () => expectLater(
        squarePng(utf8.encode('not a picture')),
        throwsA(
          isA<ValidationFailure>().having(
            (failure) => failure.reason,
            'reason',
            ValidationReason.pictureInvalid,
          ),
        ),
      ),
    );
  });
}
