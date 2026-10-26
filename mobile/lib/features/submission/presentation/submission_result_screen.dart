import 'package:flutter/material.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
import 'package:ecosnap/shared/models/submission_result.dart';

String prettyCategory(String? c) {
  if (c == null) return 'Not classified';
  if (c == 'ewaste') return 'E-waste';
  return c[0].toUpperCase() + c.substring(1);
}

class SubmissionResultScreen extends StatelessWidget {
  final SubmissionResult result;
  const SubmissionResultScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final approved = result.isApproved;
    final color = approved ? Colors.green : Colors.orange;
    final confidence = result.confidence;

    return Scaffold(
      appBar: AppBar(title: const Text('Result'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(approved ? Icons.check_circle : Icons.hourglass_top, size: 72, color: color),
            const SizedBox(height: 12),
            Text(
              approved ? 'Photo classified' : 'Under review',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(result.message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text('Category'),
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
                    if (result.pointsAwarded > 0) ...[
                      const SizedBox(height: 8),
                      Text('Points earned: ${result.pointsAwarded}',
                          style: Theme.of(context).textTheme.titleMedium),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const SubmitScreen())),
              icon: const Icon(Icons.photo_camera),
              label: const Text('Scan another'),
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