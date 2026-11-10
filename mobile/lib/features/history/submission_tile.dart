import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// One row of the Submissions history: the photo, what it was, when, and one status chip
class SubmissionTile extends StatelessWidget {
  final Map<String, dynamic> s;
  const SubmissionTile({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final id = (s['id'] as num).toInt();
    final status = s['status'] as String;
    final qty = (s['quantity'] as num?)?.toInt() ?? 1;
    final points = (s['pointsAwarded'] as num?)?.toInt() ?? 0;
    final category = (s['finalCategory'] ?? s['aiCategory']) as String?;

    String title;
    Widget chip;
    switch (status) {
      case 'approved':
        title = '${prettyCategory(category)} x$qty';
        chip = const StatusChip('Approved', tone: Tone.success);
        break;
      case 'rejected':
        title = 'Item not clear';
        final reason = (s['rejectionReason'] as String?)?.trim();
        chip = StatusChip(reason == null || reason.isEmpty ? 'Rejected' : 'Rejected: $reason', tone: Tone.danger);
        break;
      default:
        title = category == null ? 'Photo #$id' : '${prettyCategory(category)} x$qty';
        chip = const StatusChip('Waiting', tone: Tone.warn);
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(color: c.surfaceAlt, child: AuthImage(key: ValueKey('hist-$id'), path: '/me/submissions/$id/image', width: 64, height: 64, fit: BoxFit.cover)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(formatRelativeDay(s['submittedAt'] as String?), style: TextStyle(fontSize: 13.5, color: c.muted)),
                  const SizedBox(height: 6),
                  Align(alignment: Alignment.centerLeft, child: chip),
                ],
              ),
            ),
            if (status == 'approved') Text('+$points', style: TextStyle(color: c.success, fontWeight: FontWeight.w800, fontSize: 18)),
          ],
        ),
      ),
    );
  }
}
