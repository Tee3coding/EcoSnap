import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/schedule/booking_screen.dart';
import 'package:ecosnap/features/schedule/schedule_screen.dart';
import 'package:ecosnap/shared/utils/format_schedule.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// One row of the Submissions history: the photo, what it was, when, and one status chip
class SubmissionTile extends StatelessWidget {
  final Map<String, dynamic> s;
  final VoidCallback? onChanged; // called after a booking was made or changed, so the list can reload
  const SubmissionTile({super.key, required this.s, this.onChanged});

  // An automatically approved photo: tap to book a drop-off, or to see the booking
  Future<void> _open(BuildContext context) async {
    final id = (s['id'] as num).toInt();
    final bookingId = (s['bookingId'] as num?)?.toInt();
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => bookingId != null ? BookingScreen(bookingId: bookingId) : ScheduleScreen(submissionId: id),
    ));
    onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final id = (s['id'] as num).toInt();
    final status = s['status'] as String;
    final qty = (s['quantity'] as num?)?.toInt() ?? 1;
    final points = (s['pointsAwarded'] as num?)?.toInt() ?? 0;
    final category = (s['finalCategory'] ?? s['aiCategory']) as String?;

    final held = (s['pointsHeld'] as num?)?.toInt() ?? 0;
    final bookingAt = s['bookingAt'] as String?; // "2026-11-20 14:30"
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
      case 'auto_approved':
        title = '${prettyCategory(category)} x$qty';
        chip = bookingAt != null && bookingAt.length >= 16
            ? StatusChip('Booked ${slotLabel(bookingAt.substring(0, 10), bookingAt.substring(11, 16))}', tone: Tone.info, icon: Icons.calendar_month_outlined)
            : const StatusChip('Schedule drop-off', tone: Tone.success, icon: Icons.calendar_month_outlined);
        break;
      case 'expired':
        title = '${prettyCategory(category)} x$qty';
        chip = const StatusChip('Expired, points not given', tone: Tone.neutral);
        break;
      default:
        title = category == null ? 'Photo #$id' : '${prettyCategory(category)} x$qty';
        chip = const StatusChip('Waiting', tone: Tone.warn);
    }

    final tappable = status == 'auto_approved';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: tappable ? () => _open(context) : null,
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
            if (status == 'auto_approved' && held > 0)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('$held', style: TextStyle(color: c.warn, fontWeight: FontWeight.w800, fontSize: 18)),
                  Text('on hold', style: TextStyle(color: c.muted, fontSize: 11.5)),
                ],
              ),
          ],
        ),
      ),
      ),
    );
  }
}
