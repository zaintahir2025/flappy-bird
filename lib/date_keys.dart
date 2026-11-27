/// Standardized date and week key generation for challenges and storage.
///
/// Ensures UTC normalization and ISO-8601 week number calculation
/// without daylight saving time (DST) drift or year-boundary anomalies.
library;

/// Formats a [DateTime] into a calendar day key `YYYY-MM-DD` using UTC components.
String dayKey(DateTime d) {
  final utc = DateTime.utc(d.year, d.month, d.day);
  final y = utc.year.toString().padLeft(4, '0');
  final m = utc.month.toString().padLeft(2, '0');
  final day = utc.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

/// Computes the ISO-8601 week key in the format `YYYY-Www` (e.g. `2026-W01`).
///
/// Uses UTC calendar dates to guarantee DST immunity. The ISO-8601 year
/// is determined by the Thursday of the week containing [d].
String weekKey(DateTime d) {
  final date = DateTime.utc(d.year, d.month, d.day);

  // In ISO-8601, Monday is day 1 and Sunday is day 7.
  // The Thursday of the week determines the ISO year.
  final thursday = date.add(Duration(days: 4 - date.weekday));
  final isoYear = thursday.year;

  // The first Thursday of the ISO year is in the week containing Jan 4.
  final jan4 = DateTime.utc(isoYear, 1, 4);
  final firstThursday = jan4.add(Duration(days: 4 - jan4.weekday));

  final weekNumber = 1 + (thursday.difference(firstThursday).inDays ~/ 7);
  final weekPadded = weekNumber.toString().padLeft(2, '0');
  return '$isoYear-W$weekPadded';
}
