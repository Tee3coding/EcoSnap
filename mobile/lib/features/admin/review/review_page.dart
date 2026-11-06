import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/review/review_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  String _status = 'pending_review';
  late Future<Map<String, dynamic>> _future;
  bool _selecting = false; // bulk mode: tick several waiting submissions, then approve or reject them
  final Set<int> _selected = {};
  List<int> _visibleIds = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/submissions?status=$_status&limit=50');

  void _reload() => setState(() {
        _selected.clear();
        _future = _load();
      });

  Future<void> _open(int id) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ReviewDetailScreen(submissionId: id)),
    );
    if (changed == true && mounted) _reload();
  }

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  Future<String?> _askReason() {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject ${_selected.length} submissions'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 255,
          decoration: const InputDecoration(labelText: 'Reason (shown to the residents)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (c.text.trim().length >= 3) Navigator.pop(ctx, c.text.trim());
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmApprove() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Approve ${_selected.length} submissions?'),
        content: const Text(
            'Each one is approved with the AI category and the quantity the resident entered, and the points are given. '
            'Open a submission on its own if you need to change the category or quantity.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Approve all')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _bulk(String action) async {
    String? reason;
    if (action == 'reject') {
      reason = await _askReason();
      if (reason == null || !mounted) return;
    } else if (!await _confirmApprove() || !mounted) {
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _api.post('/admin/submissions/bulk', {
        'ids': _selected.toList(),
        'action': action,
        if (reason != null) 'reason': reason,
      });
      final done = (res['done'] as List).length;
      final failed = (res['failed'] as List).cast<Map<String, dynamic>>();
      messenger.showSnackBar(SnackBar(
        content: Text(failed.isEmpty
            ? '$done submissions ${action == 'approve' ? 'approved' : 'rejected'}.'
            : '$done done, ${failed.length} failed: ${failed.first['error']}'),
      ));
      if (mounted) {
        setState(() => _selecting = failed.isNotEmpty);
        _reload();
      }
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSelect = _status == 'pending_review';
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox.shrink(),
              const Spacer(),
              if (canSelect)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _selecting = !_selecting;
                    _selected.clear();
                  }),
                  icon: Icon(_selecting ? Icons.close : Icons.checklist),
                  label: Text(_selecting ? 'Cancel' : 'Select'),
                ),
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
                showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'pending_review', label: Text('Waiting')),
              ButtonSegment(value: 'approved', label: Text('Approved')),
              ButtonSegment(value: 'rejected', label: Text('Rejected')),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() {
              _status = s.first;
              _selecting = false;
              _selected.clear();
              _future = _load();
            }),
          ),
          if (_selecting && canSelect) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${_selected.length} selected'),
                TextButton(
                  onPressed: () => setState(() {
                    if (_selected.length == _visibleIds.length) {
                      _selected.clear();
                    } else {
                      _selected
                        ..clear()
                        ..addAll(_visibleIds);
                    }
                  }),
                  child: Text(_selected.length == _visibleIds.length && _visibleIds.isNotEmpty ? 'Clear' : 'Select all'),
                ),
                FilledButton.icon(
                  onPressed: _busy || _selected.isEmpty ? null : () => _bulk('approve'),
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy || _selected.isEmpty ? null : () => _bulk('reject'),
                  icon: const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
              ],
            ),
          ],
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${snap.error}'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _reload, child: const Text('Retry')),
                      ],
                    ),
                  );
                }
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                _visibleIds = [for (final s in items) (s['id'] as num).toInt()];
                if (items.isEmpty) {
                  return const Center(child: Text('No submissions here'));
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _tile(items[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Map<String, dynamic> s) {
    final c = context.colors;
    final id = (s['id'] as num).toInt();
    final status = s['status'] as String;
    final confidence = (s['confidence'] as num?)?.toDouble();
    final checkable = _selecting && status == 'pending_review';
    final selected = _selected.contains(id);

    Widget trailing;
    if (status == 'approved') {
      trailing = Row(mainAxisSize: MainAxisSize.min, children: [
        Text('+${s['pointsAwarded']} pts', style: TextStyle(fontWeight: FontWeight.w800, color: c.success)),
        const SizedBox(width: 10),
        StatusChip.status(status),
      ]);
    } else if (status == 'pending_review' && s['lowConfidence'] == true) {
      trailing = const StatusChip('Low confidence', tone: Tone.danger);
    } else {
      trailing = StatusChip.status(status);
    }

    return Card(
      color: selected ? c.successSoft : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: checkable ? () => _toggle(id) : () => _open(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (checkable) ...[Checkbox(value: selected, onChanged: (_) => _toggle(id)), const SizedBox(width: 6)],
              UserAvatar(url: s['userAvatarUrl'] as String?, name: '${s['userName']}', radius: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${s['id']}  ${prettyCategory(s['aiCategory'] as String?)}'
                      '${confidence != null ? '  (${(confidence * 100).round()}%)' : ''}',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    Text('${s['userName']}  -  ${formatDate(s['submittedAt'] as String?)}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                    if ((s['itemDescription'] as String?)?.isNotEmpty == true)
                      Text('${s['itemDescription']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.faint)),
                  ],
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
