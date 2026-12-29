import 'package:coretaqwa/core/config/env.dart';
import 'package:coretaqwa/core/errors/app_failure.dart';
import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/features/auth/domain/auth_status.dart';
import 'package:coretaqwa/features/help/data/help_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FunctionException;

import '../helpers/pump_app.dart';

void main() {
  Future<TestApp> openHelp(WidgetTester tester, AppLanguage language) async {
    // Help is most useful before someone has an account.
    final app = TestApp(tester, language, status: const Guest('guest-id'));
    await app.start();
    await app.tap(app.l10n.navProfile);
    await app.tap(app.l10n.helpTitle);
    return app;
  }

  testInBothLanguages('ready answers open without asking the AI', (
    tester,
    language,
  ) async {
    final app = await openHelp(tester, language);
    final l10n = app.l10n;
    expect(find.text(l10n.helpCodeAnswer), findsNothing);
    await app.tap(l10n.helpCodeQuestion);
    expect(find.text(l10n.helpCodeAnswer), findsOneWidget);
    expect(find.text(l10n.helpNotice), findsOneWidget);
    expect(find.text(Env.missingSupportEmail), findsOneWidget);
    expect(app.help.asked, isEmpty);
  });

  testInBothLanguages('a guest asks and reports the answer once', (
    tester,
    language,
  ) async {
    final app = await openHelp(tester, language);
    final l10n = app.l10n;
    await app.tap(l10n.helpAsk);
    expect(find.text(l10n.helpQuestionTooShort), findsOneWidget);
    expect(app.help.asked, isEmpty);

    app.help.answer = 'افتح "الرئيسية" ثم اختر دورة.';
    await app.type(l10n.helpQuestion, ' Where are courses? ');
    await app.tap(l10n.helpAsk);
    expect(app.help.asked, ['Where are courses?']);
    expect(find.text(l10n.helpAnswer), findsOneWidget);
    expect(find.text(l10n.helpAnswerNote), findsOneWidget);
    // An Arabic answer reads from the right in the English app too.
    expect(app.directionOf(find.text(app.help.answer!)), TextDirection.rtl);

    await app.tap(l10n.helpReport);
    app.help.nextFailure = const OfflineFailure();
    await tester.enterText(find.byType(TextFormField).last, 'It is wrong');
    await app.tap(l10n.reportSend);
    expect(find.text(l10n.errorOffline), findsOneWidget);
    // The text is still there.
    await app.tap(l10n.helpReport);
    expect(find.text('It is wrong'), findsOneWidget);
    await app.tap(l10n.reportSend);
    expect(app.help.reports, [
      'It is wrong|Where are courses?|${app.help.answer}',
    ]);
    expect(find.text(l10n.reportSent), findsOneWidget);
    expect(find.text(l10n.helpReport), findsNothing);
  });

  testInBothLanguages('an unknown answer and failures are explained', (
    tester,
    language,
  ) async {
    final app = await openHelp(tester, language);
    final l10n = app.l10n;
    app.help.answer = null;
    await app.type(l10n.helpQuestion, 'What is the weather?');
    await app.tap(l10n.helpAsk);
    expect(find.text(l10n.helpUnknown), findsOneWidget);
    expect(find.text(l10n.helpReport), findsNothing);

    for (final (failure, text) in [
      (const ValidationFailure(ValidationReason.helpLimit), l10n.helpLimit),
      (
        const ValidationFailure(ValidationReason.helpUnavailable),
        l10n.helpUnavailable,
      ),
      (const OfflineFailure(), l10n.errorOffline),
    ]) {
      app.help.nextFailure = failure;
      await app.tap(l10n.helpAsk);
      expect(find.text(text), findsOneWidget);
      expect(find.text(l10n.helpUnknown), findsNothing);
      // The question is kept.
      expect(find.text('What is the weather?'), findsOneWidget);
    }
  });

  test('server problems become failures the app can explain', () {
    AppFailure of(int status, Object? details) =>
        helpFailure(FunctionException(status: status, details: details));
    ValidationReason reason(AppFailure failure) =>
        (failure as ValidationFailure).reason;
    expect(
      reason(of(429, {'problem': 'limit_reached'})),
      ValidationReason.helpLimit,
    );
    expect(
      reason(of(429, {'problem': 'busy'})),
      ValidationReason.helpUnavailable,
    );
    expect(reason(of(404, 'not found')), ValidationReason.helpUnavailable);
    expect(of(401, null), isA<SessionExpiredFailure>());
  });
}
