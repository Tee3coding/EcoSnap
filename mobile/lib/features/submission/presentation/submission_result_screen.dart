import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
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
    final tone = rejected ? Tone.danger : Tone.warn;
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
                child: Icon(rejected ? Icons.close_rounded : Icons.schedule, size: 52, color: fg),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              rejected ? 'Photo not accepted' : 'Waiting for confirmation',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(result.message, textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 14.5)),
            const SizedBox(height: 24),
            if (rejected)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [Icon(Icons.lightbulb_outline, color: c.info, size: 20), const SizedBox(width: 8), Text('Tips for a good photo', style: TextStyle(fontWeight: FontWeight.w800, color: c.info))]),
                    const SizedBox(height: 10),
                    for (final tip in const [
                      'Take a real photo, not a screenshot or drawing',
                      'One type of item per photo',
                      'Good light, with the item in focus',
                      'A plain background, and no faces or personal information',
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.check, size: 16, color: c.info), const SizedBox(width: 8), Expanded(child: Text(tip))]),
                      ),
                  ],
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      _fact(context, 'AI suggestion', prettyCategory(result.category)),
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
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
              onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const SubmitScreen())),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(rejected ? 'Take another photo' : 'Scan another'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Back to home'),
            ),
          ],
        ),
      ),
    );
  }
}
