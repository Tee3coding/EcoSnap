import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Map<String, dynamic>> _future;

  static const _categoryColors = {
    'plastic': Color(0xFF3A8DDE),
    'paper': Color(0xFFE2A23B),
    'glass': Color(0xFF2FA37A),
    'metal': Color(0xFF7E8B97),
    'ewaste': Color(0xFF8A63C9),
    'organic': Color(0xFFB8745A),
  };

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/admin/stats');

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return ErrorState('${snap.error}', onRetry: _refresh);
        final d = snap.data!;
        final categories = (d['byCategory'] as List).cast<Map<String, dynamic>>();
        final maxItems = categories.fold<int>(1, (m, x) => (x['items'] as int) > m ? x['items'] as int : m);

        return ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            Row(
              children: [
                Text('Last 30 days and today', style: TextStyle(color: c.muted)),
                const Spacer(),
                OutlinedButton.icon(onPressed: _refresh, icon: const Icon(Icons.refresh, size: 18), label: const Text('Refresh')),
              ],
            ),
            const SizedBox(height: 14),
            StatGrid(
              tiles: [
                StatTile(icon: Icons.pending_actions, label: 'Pending reviews', value: formatNumber((d['pendingReviews'] as num).toInt()), tone: Tone.warn),
                StatTile(icon: Icons.people_outline, label: 'Residents', value: formatNumber((d['totalUsers'] as num).toInt()), tone: Tone.info),
                StatTile(icon: Icons.today_outlined, label: 'Submissions today', value: formatNumber((d['submissionsToday'] as num).toInt()), tone: Tone.success),
                StatTile(icon: Icons.photo_library_outlined, label: 'Total submissions', value: formatNumber((d['totalSubmissions'] as num).toInt()), tone: Tone.success),
                StatTile(icon: Icons.star_outline_rounded, label: 'Points issued', value: formatNumber((d['pointsIssued'] as num).toInt()), tone: Tone.accent),
              ],
            ),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, box) {
              final chart = Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Items recycled by category', style: Theme.of(context).textTheme.titleMedium),
                      Text('Last 30 days', style: TextStyle(fontSize: 12.5, color: c.muted)),
                      const SizedBox(height: 14),
                      if (categories.isEmpty)
                        Text('No data yet', style: TextStyle(color: c.muted))
                      else
                        for (final x in categories)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              children: [
                                SizedBox(width: 80, child: Text(prettyCategory(x['category'] as String?), style: TextStyle(color: c.muted))),
                                Expanded(
                                  child: LinearProgressIndicator(
                                    value: (x['items'] as int) / maxItems,
                                    minHeight: 14,
                                    color: _categoryColors[x['category']] ?? context.scheme.primary,
                                    backgroundColor: c.surfaceAlt,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                ),
                                SizedBox(width: 50, child: Text('${x['items']}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              );
              final export = context.read<AuthProvider>().user?.can('export') == true ? const ExportCard() : null;
              if (box.maxWidth >= 900 && export != null) {
                return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 6, child: chart), const SizedBox(width: 16), Expanded(flex: 4, child: export)]);
              }
              return Column(children: [chart, if (export != null) export]);
            }),
          ],
        );
      },
    );
  }
}

// A number card for the admin pages: tinted icon, big value, label
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Tone tone;
  final double width;
  const StatTile({super.key, required this.icon, required this.label, required this.value, this.tone = Tone.success, this.width = 220});

  StatTile withWidth(double w) => StatTile(icon: icon, label: label, value: value, tone: tone, width: w);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconTile(icon, tone: tone),
                  Text(value, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 14),
              Text(label, style: TextStyle(color: context.colors.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

// Number cards that share the row equally: 5 across on a wide screen, fewer on a narrow one
class StatGrid extends StatelessWidget {
  final List<StatTile> tiles;
  const StatGrid({super.key, required this.tiles});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = (box.maxWidth ~/ 190).clamp(1, 5);
      const gap = 16.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final t in tiles) t.withWidth(w)]);
    });
  }
}
