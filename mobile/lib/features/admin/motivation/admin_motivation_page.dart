import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/motivation/announcement_card.dart';
import 'package:ecosnap/features/admin/motivation/tips_card.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Lets an admin edit the motivational lines added to notifications and the daily reminder.
class AdminMotivationPage extends StatefulWidget {
  const AdminMotivationPage({super.key});

  @override
  State<AdminMotivationPage> createState() => _AdminMotivationPageState();
}

class _AdminMotivationPageState extends State<AdminMotivationPage> {
  static const _kinds = {
    'points_earned': ('Points approved', 'Added when a submission is approved'),
    'review_result': ('Submission rejected', 'Added when a submission is rejected'),
    'redemption': ('Reward redeemed', 'Added when a resident redeems a reward'),
    'daily': ('Daily reminder', 'The body of the daily reminder (sent to residents who have not scanned today)'),
  };

  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/motivation');

  void _reload() => setState(() => _future = _load());

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (mounted) _reload();
    } on ApiException catch (e) {
      if (e.status == 401) {
        if (mounted) await context.read<AuthProvider>().logout();
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askText(String title, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 400,
          child: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 255,
            decoration: const InputDecoration(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.length >= 3) Navigator.pop(ctx, text);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _add(String kind) async {
    final text = await _askText('New ${_kinds[kind]!.$1.toLowerCase()} message');
    if (text == null || !mounted) return;
    await _run(() => _api.post('/admin/motivation', {'kind': kind, 'message': text}));
  }

  Future<void> _edit(Map<String, dynamic> m) async {
    final text = await _askText('Edit message', initial: '${m['message']}');
    if (text == null || !mounted) return;
    await _run(() => _api.patch('/admin/motivation/${m['id']}', {'message': text}));
  }

  Future<void> _toggle(Map<String, dynamic> m) =>
      _run(() => _api.patch('/admin/motivation/${m['id']}', {'isActive': m['isActive'] != true}));

  Future<void> _delete(Map<String, dynamic> m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete message?'),
        content: Text('${m['message']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() => _api.delete('/admin/motivation/${m['id']}'));
  }

  Widget _row(Map<String, dynamic> m) {
    final active = m['isActive'] == true;
    return ListTile(
      title: Text('${m['message']}', style: TextStyle(color: active ? null : context.colors.muted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit',
              onPressed: _busy ? null : () => _edit(m)),
          IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete',
              onPressed: _busy ? null : () => _delete(m)),
          Tooltip(
            message: active ? 'In use' : 'Switched off',
            child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(m)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 900) return const Column(children: [AnnouncementCard(), TipsCard()]);
          return const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: AnnouncementCard()), SizedBox(width: 16), Expanded(child: TipsCard())],
          );
        }),
        Row(
          children: [
            Text('Motivational messages', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
          ],
        ),
        const SizedBox(height: 4),
        const Text('One active message is picked at random each time. Switch a message off to stop using it.'),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
            final all = (snap.data!['messages'] as List).cast<Map<String, dynamic>>();
            return LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth >= 900 ? 2 : 1;
              final w = (box.maxWidth - 16 * (cols - 1)) / cols;
              return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final entry in _kinds.entries)
                  SizedBox(
                    width: w,
                    child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ListTile(
                            title: Text(entry.value.$1, style: Theme.of(context).textTheme.titleMedium),
                            subtitle: Text(entry.value.$2),
                            trailing: TextButton.icon(
                              onPressed: _busy ? null : () => _add(entry.key),
                              icon: const Icon(Icons.add),
                              label: const Text('Add'),
                            ),
                          ),
                          for (final m in all.where((m) => m['kind'] == entry.key)) _row(m),
                        ],
                      ),
                    ),
                  )),
              ],
            );
            });
          },
        ),
      ],
    );
  }
}
