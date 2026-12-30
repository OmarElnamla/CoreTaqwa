import 'dart:ui' as ui;

import 'package:coretaqwa/core/pictures/crop_screen.dart';
import 'package:coretaqwa/core/pictures/picture_picker.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/theme/app_theme.dart';
import 'package:coretaqwa/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

/// 300 x 100: red, blue and green squares from left to right.
Future<ui.Image> stripes() {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  for (final (i, color) in [0xFFFF0000, 0xFF0000FF, 0xFF00FF00].indexed) {
    canvas.drawRect(
      Rect.fromLTWH(i * 100, 0, 100, 100),
      Paint()..color = Color(color),
    );
  }
  return recorder.endRecording().toImage(300, 100);
}

void main() {
  late AppLocalizations l10n;
  PictureCrop? result;

  /// Opens the page for [shape] with the striped picture.
  Future<ui.Image> open(
    WidgetTester tester,
    AppLanguage language,
    CropShape shape, {
    Size size = const Size(400, 800),
    double textScale = 1,
  }) async {
    result = null;
    l10n = lookupAppLocalizations(language.locale);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final image = (await tester.runAsync(stripes))!;
    await tester.pumpWidget(
      MaterialApp(
        locale: language.locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.build(
          Brightness.light,
          isArabic: language == AppLanguage.arabic,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CropScreen(image: image, shape: shape),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return image;
  }

  testInBothLanguages('drag chooses another part', (tester, language) async {
    final semantics = tester.ensureSemantics();
    final image = await open(tester, language, CropShape.avatar);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    // To the left, far past the edge: the green end, never beyond it.
    // The finger moves the picture the same way in Arabic.
    await tester.dragFrom(const Offset(200, 300), const Offset(-190, 0));
    await tester.dragFrom(const Offset(390, 300), const Offset(-380, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cropUse));
    await tester.pumpAndSettle();
    expect(result!.source, const Rect.fromLTWH(200, 0, 100, 100));

    final color = await tester.runAsync(() async {
      final png = await cropPng(image, result!, CropShape.avatar);
      final codec = await ui.instantiateImageCodec(png);
      final small = (await codec.getNextFrame()).image;
      expect((small.width, small.height), (256, 256));
      final pixels = (await small.toByteData())!;
      return [
        for (final x in [2, 128, 253]) pixels.getUint32((128 * 256 + x) * 4),
      ];
    });
    expect(color, everyElement(0x00FF00FF));
    semantics.dispose();
  });

  testInBothLanguages('zoom, turn and cancel', (tester, language) async {
    final image = await open(tester, language, CropShape.cover);
    // The middle is chosen at first, as wide as the frame.
    await tester.tap(find.byTooltip(l10n.cropRotate));
    await tester.pumpAndSettle();
    final slider = tester.widget<Slider>(find.byType(Slider));
    slider.onChanged!(2);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cropUse));
    await tester.pumpAndSettle();
    expect(result!.turns, 1);
    // Upright the picture is 100 wide, and half of that at twice the size.
    expect(result!.source.width, closeTo(50, 0.01));
    expect(result!.source.center, const Offset(50, 150));
    // Red was at the left, so it is at the top after a turn to the right.
    final top = await tester.runAsync(() async {
      final png = await cropPng(image, (
        source: const Rect.fromLTWH(0, 0, 100, 56.25),
        turns: 1,
      ), CropShape.cover);
      final codec = await ui.instantiateImageCodec(png);
      final cover = (await codec.getNextFrame()).image;
      expect((cover.width, cover.height), (1280, 720));
      return (await cover.toByteData())!.getUint32((360 * 1280 + 640) * 4);
    });
    expect(top, 0xFF0000FF);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testInBothLanguages('pinch zooms', (tester, language) async {
    await open(tester, language, CropShape.avatar);
    final a = await tester.startGesture(const Offset(180, 300));
    final b = await tester.startGesture(const Offset(220, 300), pointer: 9);
    await a.moveTo(const Offset(150, 300));
    await b.moveTo(const Offset(250, 300));
    await a.moveTo(const Offset(100, 300));
    await b.moveTo(const Offset(300, 300));
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.cropUse));
    await tester.pumpAndSettle();
    expect(result!.source.width, lessThan(60));
  });

  testInBothLanguages('fits a short screen', (tester, language) async {
    await open(tester, language, CropShape.cover, size: const Size(720, 360));
    expect(tester.takeException(), isNull);
  });

  testInBothLanguages('fits large text', (tester, language) async {
    await open(tester, language, CropShape.avatar, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
