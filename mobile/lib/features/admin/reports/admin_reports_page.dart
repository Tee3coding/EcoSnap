import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

// Reports from residents about posts, comments or other residents
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({super.key});

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  String _status = 'open';
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;
  Future<Map<String, dynamic>> _load() => _api.get('/admin/reports?status=$_status&limit=50');
  void _reload() => setState(() => _future = _load());

  Future<String?> _askNote(String title) {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 400,
          child: TextField(
            controller: c,
            autofocus: true,
            maxLength: 255,
            decoration: const InputDecoration(labelText: 'Reason (shown to the author)', border: OutlineInputBorder()),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (c.text.trim().length >= 3) Navigator.pop(ctx, c.text.trim());
            },
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _resolve(Map<String, dynamic> r, String action) async {
    String? note;
    if (action != 'dismiss') {
      final title = switch (action) {
        'hide' => 'Hide this ${r['targetType']}',
        'delete' => 'Delete this comment',
        _ => 'Warn ${r['owner']?['name'] ?? 'the author'}',
      };
      note = await _askNote(title);
      if (note == null || !mounted) return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/admin/reports/${r['id']}/resolve', {'action': action, if (note != null) 'note': note});
      messenger.showSnackBar(SnackBar(content: Text(action == 'dismiss' ? 'Report dismissed.' : 'Done.')));
      if (mounted) _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(Map<String, dynamic> r) {
    final type = r['targetType'] as String;
    final open = r['status'] == 'open';
    final owner = r['owner'] as Map<String, dynamic>?;
    final preview = r['preview'] as String?;
    final gone = type != 'user' && r['preview'] == null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Chip(label: Text(type)),
                const SizedBox(width: 8),
                if ((r['reportCount'] as num) > 1) Text('${r['reportCount']} reports', style: const TextStyle(color: Colors.orange)),
                const Spacer(),
                Text(open ? 'Open' : '${r['status']}'.toUpperCase(),
                    style: TextStyle(color: open ? Colors.orange : Colors.grey, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            Text('Reported by ${r['reporterName']} - ${timeAgo(r['createdAt'] as String?)}',
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 4),
            Text('Reason: ${r['reason']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (owner != null) Text('${type == 'user' ? 'Resident' : 'Author'}: ${owner['name']}'),
            if (preview != null) Text('"$preview"'),
            if (gone) const Text('The reported content no longer exists.', style: TextStyle(color: Colors.grey)),
            if (r['contentStatus'] == 'hidden') const Text('Already hidden.', style: TextStyle(color: Colors.red)),
            if (r['note'] != null) Text('Note: ${r['note']}', style: const TextStyle(color: Colors.grey)),
            if (open) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(onPressed: _busy ? null : () => _resolve(r, 'dismiss'), child: const Text('Dismiss')),
                  if (type != 'user' && !gone)
                    FilledButton(onPressed: _busy ? null : () => _resolve(r, 'hide'), child: const Text('Hide')),
                  if (type == 'comment' && !gone)
                    OutlinedButton(onPressed: _busy ? null : () => _resolve(r, 'delete'), child: const Text('Delete')),
                  if (owner != null)
                    OutlinedButton(onPressed: _busy ? null : () => _resolve(r, 'warn'), child: const Text('Warn author')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Reports', style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'open', label: Text('Open')),
              ButtonSegment(value: 'resolved', label: Text('Resolved')),
              ButtonSegment(value: 'dismissed', label: Text('Dismissed')),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() {
              _status = s.first;
              _future = _load();
            }),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${snap.error}'),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _reload, child: const Text('Retry')),
                    ]),
                  );
                }
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                if (items.isEmpty) return const Center(child: Text('No reports here'));
                return ListView(children: [for (final r in items) _card(r)]);
              },
            ),
          ),
        ],
      ),
    );
  }
}
