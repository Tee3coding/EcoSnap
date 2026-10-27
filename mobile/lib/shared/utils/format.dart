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

String statusLabel(String s) {
  switch (s) {
    case 'pending_review':
      return 'Waiting for confirmation';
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