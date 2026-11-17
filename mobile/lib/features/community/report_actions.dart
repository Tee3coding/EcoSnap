import 'package:flutter/material.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/community/community_refresh.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Reporting and blocking, shared by posts, comments and profiles

const _reasons = ['Spam', 'Harassment or bullying', 'Inappropriate content', 'Misleading or false', 'Something else'];

// Asks why, sends the report, and tells the user. [type] is post, comment or user.
Future<void> reportContent(BuildContext context, ApiClient api, {required String type, required int id}) async {
  String reason = _reasons.first;
  final details = TextEditingController();
  final send = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final c = ctx.colors;
        return AlertDialog(
          title: Row(
            children: [
              const IconTile(Icons.flag_outlined, tone: Tone.danger),
              const SizedBox(width: 14),
              Expanded(child: Text('Report this $type')),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Why are you reporting it?', style: TextStyle(color: c.muted)),
                  const SizedBox(height: 8),
                  RadioGroup<String>(
                    groupValue: reason,
                    onChanged: (v) => setLocal(() => reason = v!),
                    child: Column(
                      children: [
                        for (final r in _reasons)
                          Container(
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            decoration: BoxDecoration(
                              color: reason == r ? c.successSoft : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: RadioListTile<String>(
                              title: Text(r, style: TextStyle(fontWeight: reason == r ? FontWeight.w700 : FontWeight.w500)),
                              value: r,
                              dense: true,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6),
                    child: Text('More details (optional)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted)),
                  ),
                  TextField(
                    controller: details,
                    maxLength: 150,
                    decoration: const InputDecoration(hintText: 'Tell us more', counterText: ''),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.surfaceAlt, foregroundColor: ctx.scheme.onSurface),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Report'),
            ),
          ],
        );
      },
    ),
  );
  if (send != true || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final extra = details.text.trim();
  try {
    await api.post('/community/reports', {
      'targetType': type,
      'targetId': id,
      'reason': extra.isEmpty ? reason : '$reason: $extra',
    });
    messenger.showSnackBar(const SnackBar(content: Text('Thanks. An administrator will take a look.')));
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

// Confirms, then blocks. Returns true when the person was blocked.
Future<bool> blockUser(BuildContext context, ApiClient api, {required int userId, required String name}) async {
  final ok = await confirmSheet(
    context,
    title: 'Block $name?',
    message: 'You will no longer see each other\'s posts and comments, and neither of you can follow or comment on the other. '
        'You can unblock them later from your profile.',
    confirmLabel: 'Block',
    danger: true,
    icon: Icons.block_outlined,
  );
  if (!ok || !context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  try {
    await api.post('/community/users/$userId/block', {});
    messenger.showSnackBar(SnackBar(content: Text('$name is blocked.')));
    communityRefresh.value++; // their posts leave the feed
    return true;
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}
