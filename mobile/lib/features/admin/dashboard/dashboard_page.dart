import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/admin/stats');

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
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
                FilledButton(onPressed: _refresh, child: const Text('Retry')),
              ],
            ),
          );
        }
        final d = snap.data!;
        final categories = (d['byCategory'] as List).cast<Map<String, dynamic>>();
        final maxItems = categories.fold<int>(1, (m, c) => (c['items'] as int) > m ? c['items'] as int : m);

        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                Text('Overview', style: Theme.of(context).textTheme.headlineSmall),
                const Spacer(),
                IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _refresh),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _StatCard(icon: Icons.pending_actions, label: 'Pending reviews', value: '${d['pendingReviews']}'),
                _StatCard(icon: Icons.people, label: 'Residents', value: '${d['totalUsers']}'),
                _StatCard(icon: Icons.today, label: 'Submissions today', value: '${d['submissionsToday']}'),
                _StatCard(icon: Icons.photo_library, label: 'Total submissions', value: '${d['totalSubmissions']}'),
                _StatCard(icon: Icons.stars, label: 'Points issued', value: '${d['pointsIssued']}'),
              ],
            ),
            const SizedBox(height: 32),
            Text('Items recycled by category (last 30 days)',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: categories.isEmpty
                    ? const Text('No data yet')
                    : Column(
                        children: [
                          for (final c in categories)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  SizedBox(width: 90, child: Text('${c['category']}')),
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
            if (context.read<AuthProvider>().user?.can('export') == true) ...[
              const SizedBox(height: 24),
              const ExportCard(),
            ],
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _StatCard({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(value, style: Theme.of(context).textTheme.headlineMedium),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }
}