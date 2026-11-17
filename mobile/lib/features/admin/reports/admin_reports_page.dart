import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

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
  int? _total;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() async {
    final res = await _api.get('/admin/reports?status=$_status&limit=50');
    if (mounted) setState(() => _total = (res['total'] as num?)?.toInt());
    return res;
  }

  void _reload() => setState(() { _future = _load(); });

  Future<void> _resolve(Map<String, dynamic> r, String action) async {
    String? note;
    if (action != 'dismiss') {
      final name = r['owner']?['name'] ?? 'the author';
      note = await askReason(
        context,
        title: switch (action) {
          'hide' => 'Hide this ${r['targetType']}',
          'delete' => 'Delete this comment',
          _ => 'Warn $name',
        },
        subtitle: action == 'warn' ? '$name receives this as a warning' : 'The author is told the reason',
        confirmLabel: switch (action) {
          'hide' => 'Hide',
          'delete' => 'Delete',
          _ => 'Send warning',
        },
        danger: action != 'warn',
      );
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
    final c = context.colors;
    final type = r['targetType'] as String;
    final open = r['status'] == 'open';
    final owner = r['owner'] as Map<String, dynamic>?;
    final preview = r['preview'] as String?;
    final gone = type != 'user' && r['preview'] == null;
    final count = (r['reportCount'] as num).toInt();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: AdminCard(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusChip(type, tone: Tone.neutral),
                if (count >= 1) ...[
                  const SizedBox(width: 10),
                  StatusChip('$count ${count == 1 ? 'report' : 'reports'}', tone: Tone.warn, icon: Icons.flag_outlined),
                ],
                if (!open) ...[const SizedBox(width: 10), adminChip(context, '${r['status']}')],
                const Spacer(),
                Text('Reported by ${r['reporterName']}, ${timeAgo(r['createdAt'] as String?)}', style: TextStyle(color: c.muted, fontSize: 13.5)),
              ],
            ),
            const SizedBox(height: 18),
            Text('Reason: ${r['reason']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (owner != null) Text('${type == 'user' ? 'Resident' : 'Author'}: ${owner['name']}', style: TextStyle(color: c.muted, fontSize: 15)),
            if (preview != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('"$preview"', style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 15))),
            if (gone) Text('The reported content no longer exists.', style: TextStyle(color: c.muted)),
            if (r['contentStatus'] == 'hidden') Text('Already hidden.', style: TextStyle(color: c.danger)),
            if (r['note'] != null) Text('Note: ${r['note']}', style: TextStyle(color: c.muted)),
            if (open) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  SoftButton('Dismiss', onPressed: _busy ? null : () => _resolve(r, 'dismiss')),
                  if (type != 'user' && !gone) FilledButton(onPressed: _busy ? null : () => _resolve(r, 'hide'), child: const Text('Hide')),
                  if (type == 'comment' && !gone) SoftButton('Delete', tone: SoftTone.danger, onPressed: _busy ? null : () => _resolve(r, 'delete')),
                  if (owner != null) OutlinedButton(onPressed: _busy ? null : () => _resolve(r, 'warn'), child: const Text('Warn author')),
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
    return AdminPage(
      subtitle: _status == 'open' && _total != null ? '$_total open' : null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: PillTabs<String>(
              items: [('open', _status == 'open' && _total != null ? 'Open ($_total)' : 'Open'), ('resolved', 'Resolved'), ('dismissed', 'Dismissed')],
              value: _status,
              onChanged: (v) => setState(() {
                _status = v;
                _total = null;
                _future = _load();
              }),
            ),
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
              if (items.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.flag_outlined, title: 'No reports here'));
              return Column(children: [for (final r in items) _card(r)]);
            },
          ),
        ],
      ),
    );
  }
}
