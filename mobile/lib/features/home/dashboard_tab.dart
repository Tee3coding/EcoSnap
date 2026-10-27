import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/history/submission_tile.dart';
import 'package:ecosnap/shared/utils/format.dart';

class DashboardTab extends StatefulWidget {
  final int reloadToken;
  final VoidCallback onSeeAll;
  const DashboardTab({super.key, required this.reloadToken, required this.onSeeAll});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(DashboardTab old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _load() {
    final api = context.read<AuthProvider>().api;
    return Future.wait([api.get('/me/impact'), api.get('/me/submissions?limit=5')]);
  }

  Future<void> _refresh() async {
    final auth = context.read<AuthProvider>();
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await Future.wait([f, auth.refreshUser()]);
    } catch (_) {}
  }

  Widget _stat(String label, int value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 6),
              Text('$value', style: Theme.of(context).textTheme.titleLarge),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final points = user?.pointsBalance ?? 0;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
        children: [
          Text('Hello, ${user?.name ?? ''}', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your points'),
                  Text('$points', style: Theme.of(context).textTheme.displayMedium),
                  const SizedBox(height: 4),
                  const Text('Points are added after an administrator confirms your recycling.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('${snap.error}'),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _refresh, child: const Text('Retry')),
                    ],
                  ),
                );
              }
              final impact = snap.data![0];
              final recent = (snap.data![1]['items'] as List).cast<Map<String, dynamic>>();
              final cats = (impact['byCategory'] as List).cast<Map<String, dynamic>>();
              final maxItems = cats.fold<int>(1, (m, c) => (c['items'] as int) > m ? c['items'] as int : m);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _stat('Waiting', (impact['waiting'] as num).toInt(), Icons.hourglass_top, Colors.orange),
                      _stat('Approved', (impact['approved'] as num).toInt(), Icons.check_circle, Colors.green),
                      _stat('Rejected', (impact['rejected'] as num).toInt(), Icons.cancel, Colors.red),
                    ],
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.recycling, color: Colors.green),
                      title: const Text('Items recycled'),
                      trailing: Text('${impact['itemsRecycled']}',
                          style: Theme.of(context).textTheme.titleLarge),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Your recycling by category', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: cats.isEmpty
                          ? const Text('Confirmed items will appear here.')
                          : Column(
                              children: [
                                for (final c in cats)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Row(
                                      children: [
                                        SizedBox(width: 80, child: Text(prettyCategory(c['category'] as String?))),
                                        Expanded(
                                          child: LinearProgressIndicator(
                                            value: (c['items'] as int) / maxItems,
                                            minHeight: 12,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Text('${c['items']}'),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text('Recent activity', style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      TextButton(onPressed: widget.onSeeAll, child: const Text('See all')),
                    ],
                  ),
                  if (recent.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No submissions yet. Tap "Scan waste" to start.'),
                      ),
                    )
                  else
                    for (final s in recent) SubmissionTile(s: s),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}