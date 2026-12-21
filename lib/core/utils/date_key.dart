/// Date key helpers for Daily Puzzle rotation & streak tracking.
class DateKey {
  const DateKey._();

  static String fromDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String today() => fromDate(DateTime.now());

  static String yesterday() {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
    return fromDate(prev);
  }

  static int dayIndex(DateTime date) {
    final utcMidnight = DateTime.utc(date.year, date.month, date.day);
    final epoch = DateTime.utc(2026, 1, 1);
    return utcMidnight.difference(epoch).inDays.abs();
  }
}
