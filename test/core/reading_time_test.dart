import 'package:coretaqwa/core/settings/language.dart';
import 'package:coretaqwa/core/widgets/course_time.dart';
import 'package:coretaqwa/features/creator/domain/course_plan.dart';
import 'package:coretaqwa/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a reading time in words', () {
    String text(AppLanguage language, int from, int to) => readingTimeText((
      from: from,
      to: to,
    ), lookupAppLocalizations(language.locale));
    expect(text(AppLanguage.english, 60, 180), 'About 1 to 3 hours to read');
    expect(text(AppLanguage.english, 20, 45), 'About 20 to 45 minutes to read');
    expect(text(AppLanguage.english, 60, 60), 'About 1 hour to read');
    expect(text(AppLanguage.arabic, 60, 180), contains('من 1 إلى 3 ساعات'));
    expect(text(AppLanguage.arabic, 60, 120), contains('من ساعة إلى ساعتين'));
    expect(text(AppLanguage.arabic, 600, 1200), contains('إلى 20 ساعة'));
  });

  test('a time that the creator changed stays', () {
    const plan = CoursePlan(
      title: 'T',
      description: '',
      isArabic: true,
      sections: [],
      minutes: 90,
    );
    CoursePlan after(int? minutes) =>
        plan.withDetails(title: 'T', description: '', minutes: minutes);
    expect(after(90).isTimeFixed, isFalse);
    expect(after(120).isTimeFixed, isTrue);
    expect(after(120).edited((_) {}).isTimeFixed, isTrue);
    // Without a time, the AI works it out again.
    expect(after(null).isTimeFixed, isFalse);
  });
}
