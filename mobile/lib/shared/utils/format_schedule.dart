// Days and times of drop-off bookings. The server sends plain text ("2026-11-20", "14:30"), so no time zone is involved.

const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _long = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parse(String? s) => s == null ? null : DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s);

// "Fri 20 Nov"
String shortDay(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${_short[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

// "Friday 20 Nov 2026"
String longDay(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${_long[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
}

// "Fri 20 Nov, 14:30"
String slotLabel(String? date, String? time) => '${shortDay(date)}, ${time ?? ''}';

// "Fri" and "20" for the day strip
String weekdayOf(DateTime d) => _short[d.weekday - 1];

// "20 Nov"
String dayMonth(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${d.day} ${_months[d.month - 1]}';
}
