import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

// Send a message to every resident (shown in their notifications and as a push)
class AnnouncementCard extends StatefulWidget {
  const AnnouncementCard({super.key});

  @override
  State<AnnouncementCard> createState() => _AnnouncementCardState();
}

class _AnnouncementCardState extends State<AnnouncementCard> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final body = _body.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (title.length < 3 || body.length < 3) {
      messenger.showSnackBar(const SnackBar(content: Text('Enter a title and a message.')));
      return;
    }
    final ok = await askConfirm(
      context,
      title: 'Send to all residents?',
      subtitle: title,
      message: body,
      confirmLabel: 'Send',
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final res = await context.read<AuthProvider>().api.post('/admin/announcements', {'title': title, 'body': body});
      _title.clear();
      _body.clear();
      messenger.showSnackBar(SnackBar(content: Text('Sent to ${res['recipients']} residents.')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.scheme;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.campaign_outlined, color: s.primary, size: 28),
              const SizedBox(width: 12),
              const Text('Send an announcement', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Reaches every active resident who has announcements on.', style: TextStyle(color: context.colors.muted, fontSize: 13.5)),
          const SizedBox(height: 16),
          LabeledField('Title', child: TextField(controller: _title, maxLength: 100, decoration: const InputDecoration(counterText: ''))),
          const SizedBox(height: 14),
          LabeledField('Message', child: TextField(controller: _body, maxLength: 400, minLines: 3, maxLines: 5, decoration: const InputDecoration(counterText: ''))),
          const SizedBox(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _busy ? null : _send,
              icon: const Icon(Icons.campaign_outlined, size: 20),
              label: const Text('Send'),
            ),
          ),
        ],
      ),
    );
  }
}
