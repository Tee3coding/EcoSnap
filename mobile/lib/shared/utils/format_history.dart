import 'package:ecosnap/shared/utils/format.dart';

const _shortMonths = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

// "Today, 9:02", "Yesterday", "3 days ago", "Last week", or "12 Oct" for older ones
String formatRelativeDay(String? iso, {bool withTime = true}) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return withTime ? 'Today, ${d.hour}:${d.minute.toString().padLeft(2, '0')}' : 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return 'Last week';
  return '${d.day} ${_shortMonths[d.month - 1]}';
}

// "2 x plastic confirmed" -> "Plastic x2 confirmed" (how point notes are shown in the ledger)
String prettyPointNote(String note) {
  final m = RegExp(r'^(\d+)\s*x\s*(\w+)\s+confirmed$', caseSensitive: false).firstMatch(note.trim());
  if (m == null) return note.isEmpty ? note : note[0].toUpperCase() + note.substring(1);
  return '${prettyCategory(m.group(2)!.toLowerCase())} x${m.group(1)} confirmed';
}
