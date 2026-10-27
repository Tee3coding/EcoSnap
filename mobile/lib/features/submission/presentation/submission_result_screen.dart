import 'package:flutter/material.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
import 'package:ecosnap/shared/models/submission_result.dart';
import 'package:ecosnap/shared/utils/format.dart';

class SubmissionResultScreen extends StatelessWidget {
  final SubmissionResult result;
  const SubmissionResultScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final rejected = result.status == 'rejected';
    final color = rejected ? Colors.red : Colors.orange;
    final confidence = result.confidence;

    return Scaffold(
      appBar: AppBar(title: const Text('Result'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(rejected ? Icons.cancel : Icons.hourglass_top, size: 72, color: color),
            const SizedBox(height: 12),
            Text(
              rejected ? 'Photo not accepted' : 'Waiting for confirmation',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(result.message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            if (rejected)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Tips for a good photo', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('- Take a real photo, not a screenshot or drawing'),
                      Text('- One type of item per photo'),
                      Text('- Good light, with the item in focus'),
                      Text('- A plain background, and no faces or personal information'),
                    ],
                  ),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('AI suggestion'),
                          const Spacer(),
                          Chip(label: Text(prettyCategory(result.category))),
                        ],
                      ),
                      if (confidence != null) ...[
                        const SizedBox(height: 8),
                        Text('Confidence: ${(confidence * 100).round()}%'),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: confidence.clamp(0.0, 1.0),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                      if ((result.itemDescription ?? '').isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text('Item: ${result.itemDescription}'),
                      ],
                      if ((result.reason ?? '').isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text('Why: ${result.reason}'),
                      ],
                      const SizedBox(height: 8),
                      Text('Quantity: ${result.quantity}'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const SubmitScreen())),
              icon: const Icon(Icons.photo_camera),
              label: Text(rejected ? 'Take another photo' : 'Scan another'),
            ),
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