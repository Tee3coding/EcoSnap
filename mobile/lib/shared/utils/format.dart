String prettyCategory(String? c) {
  if (c == null || c.isEmpty) return '-';
  if (c == 'ewaste') return 'E-waste';
  return c[0].toUpperCase() + c.substring(1);
}

String formatDate(String? iso) {
  if (iso == null) return '-';
  final d = DateTime.tryParse(iso)?.toLocal();
  if (d == null) return iso;
  String t(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${t(d.month)}-${t(d.day)} ${t(d.hour)}:${t(d.minute)}';
}

// "5 min ago", "3 h ago", "2 d ago", or the date for older items
String timeAgo(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inSeconds < 60) return 'just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} h ago';
  if (diff.inDays < 7) return '${diff.inDays} d ago';
  return formatDate(iso).substring(0, 10);
}

String statusLabel(String s) {
  switch (s) {
    case 'pending_review':
      return 'Waiting for confirmation';
    case 'auto_approved':
      return 'Approved, waiting for drop-off';
    case 'expired':
      return 'Expired';
    case 'approved':
      return 'Approved';
    case 'rejected':
      return 'Rejected';
    case 'failed':
      return 'Failed';
    default:
      return s;
  }
}


// 1240 -> "1,240"
String formatNumber(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${n < 0 ? '-' : ''}$b';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

// "6 Nov, 09:12"
String formatShort(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  String t(int n) => n.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]}, ${t(d.hour)}:${t(d.minute)}';
}

// "Today, 9:02", "Yesterday", or "6 Nov"
String formatDay(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'Today, ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  if (days == 1) return 'Yesterday';
  return '${d.day} ${_months[d.month - 1]}';
}

// "3 Oct 2026"
String formatLongDate(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return '-';
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

// "Today", "Yesterday", "5 days ago", "Last week", or the date
String formatLastSeen(String? iso) {
  final d = DateTime.tryParse(iso ?? '')?.toLocal();
  if (d == null) return 'Never';
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return 'Last week';
  return formatLongDate(iso);
}
