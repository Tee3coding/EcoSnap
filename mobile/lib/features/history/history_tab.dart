import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/history/submission_tile.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class HistoryTab extends StatefulWidget {
  final int reloadToken;
  const HistoryTab({super.key, required this.reloadToken});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  String _view = 'submissions';

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
            child: Row(
              children: [
                for (final e in const [('submissions', 'Submissions'), ('points', 'Points')])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _view = e.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _view == e.$1 ? s.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: _view == e.$1 ? [BoxShadow(color: s.shadow.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))] : null,
                        ),
                        child: Text(e.$2, style: TextStyle(fontWeight: _view == e.$1 ? FontWeight.w800 : FontWeight.w500, color: _view == e.$1 ? s.primary : c.muted)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _view == 'submissions' ? 0 : 1,
            children: [
              _SubmissionsList(reloadToken: widget.reloadToken),
              _PointsList(reloadToken: widget.reloadToken),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubmissionsList extends StatefulWidget {
  final int reloadToken;
  const _SubmissionsList({required this.reloadToken});

  @override
  State<_SubmissionsList> createState() => _SubmissionsListState();
}

class _SubmissionsListState extends State<_SubmissionsList> {
  static const _limit = 20;
  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  int _seq = 0; // the newest load wins
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadFirst();
  }

  @override
  void didUpdateWidget(_SubmissionsList old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) _loadFirst();
  }

  Future<List<Map<String, dynamic>>> _fetch(int page) async {
    final data = await context.read<AuthProvider>().api.get('/me/submissions?page=$page&limit=$_limit');
    return (data['items'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> _loadFirst() async {
    final seq = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _fetch(1);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items
          ..clear()
          ..addAll(items);
        _page = 1;
        _hasMore = items.length == _limit;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted && seq == _seq) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final seq = _seq;
    setState(() => _loadingMore = true);
    try {
      final items = await _fetch(_page + 1);
      if (!mounted || seq != _seq) return;
      setState(() {
        _items.addAll(items);
        _page++;
        _hasMore = items.length == _limit;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SkeletonList();
    if (_error != null && _items.isEmpty) return ErrorState(_error!, onRetry: _loadFirst);
    return RefreshIndicator(
      onRefresh: _loadFirst,
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 60),
                EmptyState(icon: Icons.photo_camera_outlined, title: 'No submissions yet', hint: 'Tap Scan to photograph your first item.'),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
              itemCount: _items.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _loadingMore ? const Center(child: CircularProgressIndicator()) : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
                  );
                }
                return SubmissionTile(s: _items[i], onChanged: _loadFirst);
              },
            ),
    );
  }
}

class _PointsList extends StatefulWidget {
  final int reloadToken;
  const _PointsList({required this.reloadToken});

  @override
  State<_PointsList> createState() => _PointsListState();
}

class _PointsListState extends State<_PointsList> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_PointsList old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) setState(() { _future = _load(); });
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/me/points');

  Future<void> _refresh() async {
    final f = _load();
    setState(() { _future = f; });
    try {
      await f;
    } catch (_) {}
  }

  // "Plastic x2 confirmed", "Redeemed: Tote Bag", "Points adjusted by admin"
  String _title(Map<String, dynamic> t) {
    final note = ((t['note'] as String?) ?? '').trim();
    switch (t['type'] as String) {
      case 'earn':
        return note.isEmpty ? 'Points earned' : prettyPointNote(note);
      case 'redeem':
        return note.isEmpty ? 'Reward redeemed' : prettyPointNote(note);
      case 'adjustment':
        return 'Points adjusted by admin';
      case 'reversal':
        return 'Points reversed';
      default:
        return '${t['type']}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const SkeletonList();
          if (snap.hasError) return ErrorState('${snap.error}', onRetry: _refresh);
          final balance = (snap.data!['balance'] as num).toInt();
          final tx = (snap.data!['transactions'] as List).cast<Map<String, dynamic>>();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: c.successSoft, borderRadius: BorderRadius.circular(24)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Current balance', style: TextStyle(color: c.muted)),
                    const SizedBox(height: 2),
                    Text('${formatNumber(balance)} points', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: c.success)),
                  ],
                ),
              ),
              if (tx.isEmpty)
                const EmptyState(icon: Icons.stars_outlined, title: 'No point activity yet', hint: 'Your earned and spent points will show up here.')
              else
                for (final t in tx)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          IconTile((t['amount'] as num) >= 0 ? Icons.add : Icons.card_giftcard, tone: (t['amount'] as num) >= 0 ? Tone.success : Tone.neutral, size: 52),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_title(t), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text('${formatRelativeDay(t['createdAt'] as String?, withTime: false)} - Balance ${formatNumber((t['balanceAfter'] as num).toInt())}',
                                    style: TextStyle(fontSize: 13.5, color: c.muted)),
                                if (t['type'] == 'adjustment' && ((t['note'] as String?) ?? '').trim().isNotEmpty)
                                  Text('${t['note']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.faint)),
                              ],
                            ),
                          ),
                          Text(
                            '${(t['amount'] as num) >= 0 ? '+' : ''}${formatNumber((t['amount'] as num).toInt())}',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: (t['amount'] as num) >= 0 ? c.success : context.scheme.onSurface),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
