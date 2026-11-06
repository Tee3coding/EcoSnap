import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/history/submission_tile.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Home: greeting, points hero, quick actions, impact and recent activity
class DashboardTab extends StatefulWidget {
  final int reloadToken;
  final VoidCallback onSeeAll;
  final VoidCallback onScan;
  final VoidCallback onRewards;
  final Widget headerActions; // trophy and notification bell, built by the shell
  const DashboardTab({
    super.key,
    required this.reloadToken,
    required this.onSeeAll,
    required this.onScan,
    required this.onRewards,
    required this.headerActions,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late Future<List<Map<String, dynamic>>> _future;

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

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 18 ? 'Good afternoon' : 'Good evening');
  }

  Widget _quickAction(IconData icon, String label, Tone tone, VoidCallback onTap) {
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(
              children: [
                IconTile(icon, tone: tone),
                const SizedBox(height: 8),
                Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statColumn(String value, String label, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: TextStyle(fontSize: 12, color: context.colors.muted)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final points = user?.pointsBalance ?? 0;
    final c = context.colors;
    final firstName = (user?.name ?? '').split(' ').first;

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_greeting()}${firstName.isEmpty ? '' : ', $firstName'}',
                          style: Theme.of(context).textTheme.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('What will you recycle today?', style: TextStyle(color: c.muted)),
                    ],
                  ),
                ),
                widget.headerActions,
              ],
            ),
            const SizedBox(height: 18),
            HeroCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Your points', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(formatNumber(points), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 10),
                  const Divider(color: Colors.white24, height: 1),
                  const SizedBox(height: 10),
                  const Text('Points are added after an administrator confirms your recycling.',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _quickAction(Icons.photo_camera_outlined, 'Scan', Tone.success, widget.onScan),
                _quickAction(Icons.card_giftcard, 'Rewards', Tone.accent, widget.onRewards),
                _quickAction(Icons.menu_book_outlined, 'Guide', Tone.info,
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecyclingGuideScreen()))),
                _quickAction(Icons.emoji_events_outlined, 'Ranking', Tone.danger,
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LeaderboardScreen()))),
              ],
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError) return Padding(padding: const EdgeInsets.only(top: 24), child: ErrorState('${snap.error}', onRetry: _refresh));
                final impact = snap.data![0];
                final recent = (snap.data![1]['items'] as List).cast<Map<String, dynamic>>();
                final cats = (impact['byCategory'] as List).cast<Map<String, dynamic>>();
                final maxItems = cats.fold<int>(1, (m, x) => (x['items'] as int) > m ? x['items'] as int : m);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader('Your impact'),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _statColumn('${impact['itemsRecycled']}', 'recycled', c.success),
                                _statColumn('${impact['approved']}', 'approved', c.success),
                                _statColumn('${impact['waiting']}', 'waiting', c.warn),
                                if ((impact['rejected'] as num) > 0) _statColumn('${impact['rejected']}', 'rejected', c.danger),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (cats.isEmpty)
                              Text('Confirmed items will appear here.', style: TextStyle(color: c.muted))
                            else
                              for (final x in cats)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      SizedBox(width: 74, child: Text(prettyCategory(x['category'] as String?), style: TextStyle(fontSize: 12.5, color: c.muted))),
                                      Expanded(
                                        child: LinearProgressIndicator(
                                          value: (x['items'] as int) / maxItems,
                                          minHeight: 10,
                                          color: _categoryColors[x['category']] ?? context.scheme.primary,
                                          backgroundColor: c.surfaceAlt,
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                      ),
                                      SizedBox(width: 34, child: Text('${x['items']}', textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                    SectionHeader('Recent activity', action: 'See all', onAction: widget.onSeeAll),
                    if (recent.isEmpty)
                      const EmptyState(icon: Icons.photo_camera_outlined, title: 'No submissions yet', hint: 'Tap Scan to photograph your first item.')
                    else
                      for (final s in recent) SubmissionTile(s: s),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
