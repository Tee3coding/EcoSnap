import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:ecosnap/features/admin/review/review_detail_screen.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<Map<String, dynamic>> _future;
  Future<Map<String, dynamic>>? _waiting; // the first few photos waiting for review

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
    _loadWaiting();
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/admin/stats');

  void _loadWaiting() {
    final auth = context.read<AuthProvider>();
    _waiting = auth.user?.can('review') == true ? auth.api.get('/admin/submissions?status=pending_review&limit=3') : null;
  }

  void _refresh() => setState(() {
        _future = _load();
        _loadWaiting();
      });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      actions: [AdminActionButton('Refresh', icon: Icons.refresh, onPressed: _refresh)],
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ErrorState('${snap.error}', onRetry: _refresh);
          final d = snap.data!;
          final categories = [...(d['byCategory'] as List).cast<Map<String, dynamic>>()]
            ..sort((a, b) => (b['items'] as num).compareTo(a['items'] as num));
          final maxItems = categories.fold<int>(1, (m, x) => (x['items'] as num) > m ? (x['items'] as num).toInt() : m);

          final chart = AdminCard(
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Items recycled by category', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text('Last 30 days', style: TextStyle(fontSize: 13.5, color: c.muted)),
                const SizedBox(height: 18),
                if (categories.isEmpty)
                  Text('No data yet', style: TextStyle(color: c.muted))
                else
                  for (final x in categories)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(width: 92, child: Text(prettyCategory(x['category'] as String?), style: TextStyle(color: c.muted, fontSize: 15))),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: (x['items'] as num) / maxItems,
                              minHeight: 14,
                              color: _categoryColors[x['category']] ?? context.scheme.primary,
                              backgroundColor: c.surfaceAlt,
                              borderRadius: BorderRadius.circular(7),
                            ),
                          ),
                          SizedBox(width: 56, child: Text('${x['items']}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                        ],
                      ),
                    ),
              ],
            ),
          );
          final export = context.read<AuthProvider>().user?.can('export') == true ? const ExportCard() : null;

          return ListView(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
            children: [
              StatGrid(
                tiles: [
                  StatTile(icon: Icons.fact_check_outlined, label: 'Pending reviews', value: formatNumber((d['pendingReviews'] as num).toInt()), tone: Tone.warn),
                  StatTile(icon: Icons.people_outline, label: 'Residents', value: formatNumber((d['totalUsers'] as num).toInt()), tone: Tone.info),
                  StatTile(icon: Icons.photo_camera_outlined, label: 'Submissions today', value: formatNumber((d['submissionsToday'] as num).toInt()), tone: Tone.success),
                  StatTile(icon: Icons.photo_library_outlined, label: 'Total submissions', value: formatNumber((d['totalSubmissions'] as num).toInt()), tone: Tone.success),
                  StatTile(icon: Icons.star_outline_rounded, label: 'Points issued', value: formatNumber((d['pointsIssued'] as num).toInt()), tone: Tone.accent),
                ],
              ),
              const SizedBox(height: 20),
              LayoutBuilder(builder: (context, box) {
                if (box.maxWidth >= 900 && export != null) {
                  return IntrinsicHeight(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 6, child: chart), const SizedBox(width: 20), Expanded(flex: 4, child: export)]),
                  );
                }
                return Column(children: [chart, if (export != null) ...[const SizedBox(height: 20), export]]);
              }),
              if (_waiting != null) ...[const SizedBox(height: 20), _waitingCard()],
            ],
          );
        },
      ),
    );
  }

  // The first few submissions waiting for a decision
  Widget _waitingCard() {
    final c = context.colors;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Waiting for review', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              TextButton(onPressed: () => AdminChrome.open(context, 'Reviews'), child: const Text('Open reviews', style: TextStyle(fontWeight: FontWeight.w800))),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, dynamic>>(
            future: _waiting,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()));
              final items = snap.hasData ? (snap.data!['items'] as List).cast<Map<String, dynamic>>() : <Map<String, dynamic>>[];
              if (items.isEmpty) return Text('Nothing is waiting. Nice work.', style: TextStyle(color: c.muted));
              return Wrap(
                spacing: 40,
                runSpacing: 16,
                children: [
                  for (final s in items)
                    InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: ReviewDetailScreen(submissionId: (s['id'] as num).toInt())))),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(color: c.surfaceAlt, child: AuthImage(path: '/admin/submissions/${s['id']}/image', width: 76, height: 76, fit: BoxFit.cover)),
                          ),
                          const SizedBox(width: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${prettyCategory(s['aiCategory'] as String?)} x${s['quantity']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                              const SizedBox(height: 4),
                              Text('${s['userName']} - ${formatDay(s['submittedAt'] as String?).replaceFirst('Today, ', '')}', style: TextStyle(color: c.muted, fontSize: 13.5)),
                            ],
                          ),
                          const SizedBox(width: 20),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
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
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconTile(icon, tone: tone, size: 46),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)))),
                ],
              ),
              const SizedBox(height: 16),
              Text(label, style: TextStyle(color: context.colors.muted, fontSize: 14.5)),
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
  final int maxColumns;
  const StatGrid({super.key, required this.tiles, this.maxColumns = 5});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = (box.maxWidth ~/ 190).clamp(1, maxColumns);
      const gap = 16.0;
      final w = (box.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final t in tiles) t.withWidth(w)]);
    });
  }
}
