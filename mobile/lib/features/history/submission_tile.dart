import 'package:flutter/material.dart';
import 'package:ecosnap/shared/utils/format.dart';

class SubmissionTile extends StatelessWidget {
  final Map<String, dynamic> s;
  const SubmissionTile({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final status = s['status'] as String;
    final qty = (s['quantity'] as num?)?.toInt() ?? 1;
    final points = (s['pointsAwarded'] as num?)?.toInt() ?? 0;
    final category = (s['finalCategory'] ?? s['aiCategory']) as String?;

    IconData icon;
    Color color;
    String title;
    String line;
    switch (status) {
      case 'approved':
        icon = Icons.check_circle;
        color = Colors.green;
        title = '${prettyCategory(category)} x$qty';
        line = 'Approved: +$points points';
        break;
      case 'rejected':
        icon = Icons.cancel;
        color = Colors.red;
        title = 'Photo not accepted';
        line = (s['rejectionReason'] as String?) ?? 'Rejected';
        break;
      default:
        icon = Icons.hourglass_top;
        color = Colors.orange;
        title = category == null ? 'Photo #${s['id']}' : '${prettyCategory(category)} x$qty';
        line = 'Waiting for confirmation';
    }

    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        isThreeLine: true,
        title: Text(title),
        subtitle: Text(
          '$line\n${formatDate(s['submittedAt'] as String?)}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: status == 'approved'
            ? Text('+$points',
                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
            : null,
      ),
    );
  }
}