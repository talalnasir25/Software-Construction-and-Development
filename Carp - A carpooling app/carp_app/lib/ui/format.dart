// Small text helpers (no extra packages needed).
//
// Every time in the app is Islamabad time, also on a phone that is set to
// another country. Pakistan is always 5 hours ahead of UTC (no summer time).

const _aheadOfUtc = Duration(hours: 5);

/// What a clock in Islamabad shows at this moment.
DateTime islamabadClock(DateTime moment) => moment.toUtc().add(_aheadOfUtc);

/// The moment when a clock in Islamabad shows this date and time.
DateTime fromIslamabadClock(DateTime clock) =>
    DateTime.utc(clock.year, clock.month, clock.day, clock.hour, clock.minute).subtract(_aheadOfUtc);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "1,500"
String withCommas(int number) => '$number'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// "Rs 1,500"
String rs(int amount) => '${amount < 0 ? '-' : ''}Rs ${withCommas(amount.abs())}';

/// "8:05 AM"
String formatTime(DateTime moment) {
  final clock = islamabadClock(moment);
  final hour = clock.hour % 12 == 0 ? 12 : clock.hour % 12;
  return '$hour:${clock.minute.toString().padLeft(2, '0')} ${clock.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today", "Tomorrow", "Yesterday", "Thu, 30 Oct" or "Thu, 30 Oct 2025" for another year
String formatDay(DateTime moment, {DateTime? now}) {
  final day = islamabadClock(moment);
  final today = islamabadClock(now ?? DateTime.now());
  final daysAhead =
      DateTime.utc(day.year, day.month, day.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (daysAhead == 0) return 'Today';
  if (daysAhead == 1) return 'Tomorrow';
  if (daysAhead == -1) return 'Yesterday';
  final year = day.year == today.year ? '' : ' ${day.year}';
  return '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]}$year';
}

String formatDateTime(DateTime moment) => '${formatDay(moment)} · ${formatTime(moment)}';

/// The same in the middle of a sentence: "tomorrow at 8:05 AM" or "on Thu, 30 Oct at 8:05 AM"
String sayDateTime(DateTime moment) {
  final day = formatDay(moment);
  return '${day.contains(',') ? 'on $day' : day.toLowerCase()} at ${formatTime(moment)}';
}
