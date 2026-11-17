import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/schedule/schedule_screen.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
import 'package:ecosnap/shared/utils/format_schedule.dart';
import 'package:ecosnap/shared/models/submission_result.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class SubmissionResultScreen extends StatelessWidget {
  final SubmissionResult result;
  const SubmissionResultScreen({super.key, required this.result});

  Widget _fact(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: context.colors.muted)),
          const SizedBox(width: 16),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rejected = result.status == 'rejected';
    final c = context.colors;
    final confidence = result.confidence;
    // approved automatically: the points are on hold until a branch confirms the drop-off
    final auto = result.canSchedule;
    final tone = rejected ? Tone.danger : (auto ? Tone.success : Tone.warn);
    final (bg, fg) = toneColors(context, tone);

    return Scaffold(
      appBar: AppBar(title: const Text('Result'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            Center(
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(rejected ? Icons.close_rounded : (auto ? Icons.check_rounded : Icons.schedule), size: 52, color: fg),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              rejected ? 'Photo not accepted' : (auto ? 'Approved automatically' : 'Waiting for confirmation'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(result.message, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 14.5)),
            const SizedBox(height: 24),
            if (rejected) ...[
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
                  child: Column(
                    children: [
                      if ((result.reason ?? '').isNotEmpty && result.reason != result.message) _fact(context, 'Reason', result.reason!),
                      _fact(context, 'Item', (result.itemDescription ?? '').isNotEmpty ? result.itemDescription! : 'Not recognised'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(22)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [Icon(Icons.info_outline, color: c.info, size: 22), const SizedBox(width: 10), Text('Photo tips', style: TextStyle(fontWeight: FontWeight.w800, color: c.info, fontSize: 16))]),
                    const SizedBox(height: 6),
                    const Padding(
                      padding: EdgeInsets.only(left: 32),
                      child: Text('Show one item at a time, fill the frame, use daylight.', style: TextStyle(height: 1.4)),
                    ),
                  ],
                ),
              ),
            ]
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _fact(context, auto ? 'Category' : 'AI suggestion', prettyCategory(result.category)),
                      if (confidence != null) ...[
                        _fact(context, 'Confidence', '${(confidence * 100).round()}%'),
                        LinearProgressIndicator(
                          value: confidence.clamp(0.0, 1.0),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                      if ((result.itemDescription ?? '').isNotEmpty) _fact(context, 'Item', result.itemDescription!),
                      _fact(context, 'Quantity', '${result.quantity}'),
                      if ((result.reason ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Align(alignment: Alignment.centerLeft, child: Text(result.reason!, style: TextStyle(color: c.muted, fontSize: 13))),
                        ),
                      if (auto) ...[
                        const Divider(height: 24),
                        Row(
                          children: [
                            Text('Points on hold', style: TextStyle(color: c.muted)),
                            const Spacer(),
                            StatusChip('${result.pointsHeld} points', tone: Tone.warn, icon: Icons.schedule),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (auto) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: c.info, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'The points are released when the branch confirms your drop-off.${result.dropOffBy == null ? '' : ' Drop off by ${dayMonth(result.dropOffBy)}.'}',
                        style: const TextStyle(height: 1.4, fontSize: 13.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (auto) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ScheduleScreen(submissionId: result.id))),
                icon: const Icon(Icons.calendar_month_outlined, size: 20),
                label: const Text('Schedule drop-off'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Maybe later'),
              ),
            ] else ...[
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SubmitScreen())),
              icon: const Icon(Icons.photo_camera_outlined, size: 20),
              label: Text(rejected ? 'Try again' : 'Scan another'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Back to home'),
            ),
            ],
          ],
        ),
      ),
    );
  }
}
