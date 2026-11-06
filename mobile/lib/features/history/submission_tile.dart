import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class SubmissionTile extends StatelessWidget {
  final Map<String, dynamic> s;
  const SubmissionTile({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final status = s['status'] as String;
    final qty = (s['quantity'] as num?)?.toInt() ?? 1;
    final points = (s['pointsAwarded'] as num?)?.toInt() ?? 0;
    final category = (s['finalCategory'] ?? s['aiCategory']) as String?;

    IconData icon;
    Tone tone;
    String title;
    String? reason;
    switch (status) {
      case 'approved':
        icon = Icons.check_rounded;
        tone = Tone.success;
        title = '${prettyCategory(category)} x$qty';
        break;
      case 'rejected':
        icon = Icons.close_rounded;
        tone = Tone.danger;
        title = 'Photo not accepted';
        reason = (s['rejectionReason'] as String?) ?? 'Rejected';
        break;
      default:
        icon = Icons.schedule;
        tone = Tone.warn;
        title = category == null ? 'Photo #${s['id']}' : '${prettyCategory(category)} x$qty';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconTile(icon, tone: tone),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  if (reason != null) Text(reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.danger)),
                  Text(formatDate(s['submittedAt'] as String?), style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
            ),
            if (status == 'approved')
              Text('+$points', style: TextStyle(color: c.success, fontWeight: FontWeight.w800, fontSize: 17))
            else
              StatusChip.status(status),
          ],
        ),
      ),
    );
  }
}
