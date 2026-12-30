/// When to remind of something that should be finished by [dueAt]: at 18:00 the
/// day before, or else 3 hours before. Null when it is too late for both.
({DateTime at, bool isDayBefore})? reminderTime(DateTime dueAt, DateTime now) {
  final due = dueAt.toLocal();
  final dayBefore = DateTime(due.year, due.month, due.day - 1, 18);
  if (dayBefore.isAfter(now)) return (at: dayBefore, isDayBefore: true);
  final sameDay = due.subtract(const Duration(hours: 3));
  return sameDay.isAfter(now) ? (at: sameDay, isDayBefore: false) : null;
}
