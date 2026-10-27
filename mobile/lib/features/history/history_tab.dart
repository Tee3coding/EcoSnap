import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/history/submission_tile.dart';
import 'package:ecosnap/shared/utils/format.dart';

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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'submissions', label: Text('Submissions')),
              ButtonSegment(value: 'points', label: Text('Points')),
            ],
            selected: {_view},
            onSelectionChanged: (s) => setState(() {
              _view = s.first;
            }),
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
    final data = await context
        .read<AuthProvider>()
        .api
        .get('/me/submissions?page=$page&limit=$_limit');
    return (data['items'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> _loadFirst() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(items);
        _page = 1;
        _hasMore = items.length == _limit;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    setState(() {
      _loadingMore = true;
    });
    try {
      final items = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(items);
        _page++;
        _hasMore = items.length == _limit;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 8),
            FilledButton(onPressed: _loadFirst, child: const Text('Retry')),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadFirst,
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120),
                Center(child: Text('No submissions yet')),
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
                    child: _loadingMore
                        ? const Center(child: CircularProgressIndicator())
                        : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
                  );
                }
                return SubmissionTile(s: _items[i]);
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
    if (old.reloadToken != widget.reloadToken) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/me/points');

  Future<void> _refresh() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  String _typeLabel(String t) {
    switch (t) {
      case 'earn':
        return 'Points earned';
      case 'redeem':
        return 'Reward redeemed';
      case 'adjustment':
        return 'Adjustment';
      case 'reversal':
        return 'Reversal';
      default:
        return t;
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [SizedBox(height: 160), Center(child: CircularProgressIndicator())],
            );
          }
          if (snap.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                Center(child: Text('${snap.error}')),
                const SizedBox(height: 8),
                Center(child: FilledButton(onPressed: _refresh, child: const Text('Retry'))),
              ],
            );
          }
          final balance = (snap.data!['balance'] as num).toInt();
          final tx = (snap.data!['transactions'] as List).cast<Map<String, dynamic>>();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.stars, color: Colors.amber),
                  title: const Text('Current balance'),
                  trailing: Text('$balance', style: Theme.of(context).textTheme.titleLarge),
                ),
              ),
              if (tx.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No point activity yet')),
                )
              else
                for (final t in tx)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        (t['amount'] as num) >= 0 ? Icons.add_circle : Icons.remove_circle,
                        color: (t['amount'] as num) >= 0 ? Colors.green : Colors.red,
                      ),
                      title: Text(_typeLabel(t['type'] as String)),
                      subtitle: Text(
                        '${t['note'] ?? ''}\n${formatDate(t['createdAt'] as String?)}'
                        '  -  Balance ${t['balanceAfter']}',
                      ),
                      isThreeLine: true,
                      trailing: Text(
                        '${(t['amount'] as num) >= 0 ? '+' : ''}${t['amount']}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: (t['amount'] as num) >= 0 ? Colors.green : Colors.red,
                        ),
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