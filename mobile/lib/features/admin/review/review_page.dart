import 'package:flutter/material.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/review/review_detail_screen.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  String _status = 'pending_review';
  late Future<Map<String, dynamic>> _future;
  bool _selecting = false;
  final Set<int> _selected = {};
  List<int> _visibleIds = [];
  String _query = '';
  bool _busy = false;
  int? _total;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() async {
    final res = await _api.get('/admin/submissions?status=$_status&limit=50');
    if (mounted) setState(() => _total = (res['total'] as num?)?.toInt());
    return res;
  }

  void _reload() => setState(() {
        _selected.clear();
        _future = _load();
      });

  Future<void> _open(int id) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: ReviewDetailScreen(submissionId: id))),
    );
    if (changed == true && mounted) _reload();
  }

  void _toggle(int id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  Future<void> _bulk(String action) async {
    String? reason;
    final n = _selected.length;
    if (action == 'reject') {
      reason = await askReason(
        context,
        title: 'Reject $n submissions',
        subtitle: 'The residents will see this reason',
        confirmLabel: 'Reject',
        quick: const ['Blurry photo', 'Not recyclable', 'Duplicate'],
      );
      if (reason == null || !mounted) return;
    } else {
      final ok = await askConfirm(
        context,
        title: 'Approve $n submissions?',
        message: 'Each one is approved with the AI category and the quantity the resident entered, and the points are given. '
            'Open a submission on its own if you need to change the category or quantity.',
        confirmLabel: 'Approve all',
      );
      if (!ok || !mounted) return;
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

  bool _matches(Map<String, dynamic> s) {
    if (_query.isEmpty) return true;
    final hay = '${s['userName']} ${s['userEmail']} ${s['aiCategory']} ${s['itemDescription']}'.toLowerCase();
    return hay.contains(_query);
  }

  @override
  Widget build(BuildContext context) {
    final canSelect = _status == 'pending_review';
    final waitingLabel = _status == 'pending_review' && _total != null ? 'Waiting ($_total)' : 'Waiting';
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      actions: [
        if (ExportButton.allowed(context)) ExportButton(kind: 'submissions', filters: {'status': _status, 'search': _query}),
        if (canSelect)
          AdminActionButton(
            _selecting ? 'Cancel' : 'Select',
            icon: _selecting ? Icons.close : Icons.checklist,
            onPressed: () => setState(() {
              _selecting = !_selecting;
              _selected.clear();
            }),
          ),
      ],
      child: Stack(
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              final items = snap.hasData ? (snap.data!['items'] as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
              final shown = items.where(_matches).toList();
              _visibleIds = [for (final s in shown) (s['id'] as num).toInt()];
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 6, 24, 110),
                children: [
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PillTabs<String>(
                        items: [('pending_review', waitingLabel), ('approved', 'Approved'), ('rejected', 'Rejected')],
                        value: _status,
                        onChanged: (v) => setState(() {
                          _status = v;
                          _selecting = false;
                          _selected.clear();
                          _total = null;
                          _future = _load();
                        }),
                      ),
                      if (snap.hasData && _total != null)
                        Text('Showing ${shown.length} of $_total', style: TextStyle(color: context.colors.muted)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (snap.connectionState != ConnectionState.done)
                    const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()))
                  else if (snap.hasError)
                    ErrorState('${snap.error}', onRetry: _reload)
                  else if (shown.isEmpty)
                    const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.inbox_outlined, title: 'No submissions here'))
                  else
                    _table(shown),
                ],
              );
            },
          ),
          if (_selecting && canSelect) Positioned(left: 0, right: 0, bottom: 24, child: Center(child: _bulkBar())),
        ],
      ),
    );
  }

  Widget _table(List<Map<String, dynamic>> items) {
    final c = context.colors;
    final checkable = _selecting && _status == 'pending_review';
    return AdminTable(
      headers: [if (checkable) '', 'PHOTO', 'RESIDENT', 'AI SUGGESTION', 'QTY', 'STATUS', 'SUBMITTED'],
      flex: [if (checkable) 1, 2, 5, 3, 1, 3, 3],
      minWidth: 840,
      onTap: [
        for (final s in items)
          () {
            final id = (s['id'] as num).toInt();
            checkable ? _toggle(id) : _open(id);
          },
      ],
      rows: [
        for (final s in items) _row(s, checkable, c),
      ],
    );
  }

  List<Widget> _row(Map<String, dynamic> s, bool checkable, AppColors c) {
    final id = (s['id'] as num).toInt();
    final status = s['status'] as String;
    final confidence = (s['confidence'] as num?)?.toDouble();

    Widget statusCell;
    if (s['heldForDropOff'] == true) {
      statusCell = const StatusChip('Approved, waiting for drop-off', tone: Tone.info);
    } else if (status == 'pending_review' && s['lowConfidence'] == true) {
      statusCell = const StatusChip('Low confidence', tone: Tone.danger);
    } else if (status == 'approved') {
      statusCell = Row(mainAxisSize: MainAxisSize.min, children: [
        adminChip(context, status),
        const SizedBox(width: 10),
        Text('+${s['pointsAwarded']} pts', style: TextStyle(fontWeight: FontWeight.w800, color: c.success)),
      ]);
    } else {
      statusCell = adminChip(context, status);
    }

    return [
      if (checkable)
        Checkbox(
          value: _selected.contains(id),
          onChanged: (_) => _toggle(id),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(color: c.surfaceAlt, child: AuthImage(key: ValueKey('thumb-$id'), path: '/admin/submissions/$id/image', width: 84, height: 60, fit: BoxFit.cover)),
      ),
      NameCell(name: '${s['userName']}', email: s['userEmail'] as String?, avatarUrl: s['userAvatarUrl'] as String?),
      Text('${prettyCategory(s['aiCategory'] as String?)}${confidence != null ? ' (${(confidence * 100).round()}%)' : ''}',
          style: TextStyle(color: c.muted, fontSize: 15)),
      Text('x${s['quantity']}', style: TextStyle(color: c.muted, fontSize: 15)),
      statusCell,
      Text(formatDay(s['submittedAt'] as String?), style: TextStyle(color: c.muted, fontSize: 15)),
    ];
  }

  Widget _bulkBar() {
    final all = _selected.length == _visibleIds.length && _visibleIds.isNotEmpty;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(26, 12, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF16251C),
        borderRadius: BorderRadius.circular(99),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${_selected.length} selected', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(width: 18),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: const Color(0xFF7FE0AE)),
            onPressed: () => setState(() {
              if (all) {
                _selected.clear();
              } else {
                _selected
                  ..clear()
                  ..addAll(_visibleIds);
              }
            }),
            child: Text(all ? 'Clear' : 'Select all'),
          ),
          const SizedBox(width: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: c.dangerSoft, foregroundColor: c.danger),
            onPressed: _busy || _selected.isEmpty ? null : () => _bulk('reject'),
            icon: const Icon(Icons.close, size: 18),
            label: const Text('Reject'),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: _busy || _selected.isEmpty ? null : () => _bulk('approve'),
            icon: const Icon(Icons.check, size: 18),
            label: const Text('Approve'),
          ),
        ],
      ),
    );
  }
}
