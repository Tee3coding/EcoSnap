
const _short = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _long = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? _parse(String? s) => s == null ? null : DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s);

String shortDay(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${_short[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
}

String longDay(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${_long[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
}

String slotLabel(String? date, String? time) => '${shortDay(date)}, ${time ?? ''}';

String weekdayOf(DateTime d) => _short[d.weekday - 1];

String dayMonth(String? date) {
  final d = _parse(date);
  return d == null ? (date ?? '') : '${d.day} ${_months[d.month - 1]}';
}
