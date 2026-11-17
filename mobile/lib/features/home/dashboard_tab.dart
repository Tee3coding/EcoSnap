import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Home: greeting, points hero, quick actions, impact and recent activity
class DashboardTab extends StatefulWidget {
  final int reloadToken;
  final VoidCallback onSeeAll;
  final Widget headerActions; // trophy and notification bell, built by the shell
  const DashboardTab({
    super.key,
    required this.reloadToken,
    required this.onSeeAll,
    required this.headerActions,
  });

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  late Future<List<Map<String, dynamic>>> _future;
  Timer? _clock;
  String _lastGreeting = '';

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
    _lastGreeting = _greeting();
    // check the time every 30 seconds so the greeting changes by itself at 12:00 and 18:00
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _greeting() != _lastGreeting) setState(() => _lastGreeting = _greeting());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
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
    return Future.wait([api.get('/me/impact'), api.get('/me/submissions?limit=5'), api.get('/me/points'), api.get('/rewards')]);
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
    final h = DateTime.now().hour; // the phone's own clock and time zone
    if (h < 6) return 'Good night'; // midnight to 5:59
    if (h < 12) return 'Good morning'; // 6:00 to 11:59
    if (h < 18) return 'Good afternoon'; // 12:00 to 17:59
    return 'Good evening'; // 18:00 to 23:59
  }

  Widget _quickAction(IconData icon, String label, Tone tone, VoidCallback onTap) {
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 5),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                IconTile(icon, tone: tone, size: 52),
                const SizedBox(height: 10),
                Text(label, maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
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

  // Points earned today and the cheapest reward the resident cannot afford yet
  Widget _hero(int points, List<Map<String, dynamic>>? data) {
    int today = 0;
    int? nextCost;
    if (data != null && data.length >= 4) {
      final now = DateTime.now();
      for (final t in (data[2]['transactions'] as List).cast<Map<String, dynamic>>()) {
        final d = DateTime.tryParse('${t['createdAt']}')?.toLocal();
        final amount = (t['amount'] as num).toInt();
        if (d != null && amount > 0 && d.year == now.year && d.month == now.month && d.day == now.day) today += amount;
      }
      for (final r in (data[3]['rewards'] as List).cast<Map<String, dynamic>>()) {
        final cost = (r['pointCost'] as num).toInt();
        if (r['inStock'] == true && cost > points && (nextCost == null || cost < nextCost)) nextCost = cost;
      }
    }
    final c = context.colors;
    return HeroCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Your points', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(formatNumber(points), style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, color: Colors.white)))),
              if (today > 0) ...[
                const SizedBox(width: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(99)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star_outline_rounded, size: 16, color: c.accentDark),
                      const SizedBox(width: 4),
                      Text('+$today today', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c.accentDark)),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: Colors.white24, height: 1),
          const SizedBox(height: 12),
          if (nextCost != null) ...[
            Text('${formatNumber(nextCost - points)} points to your next reward', style: const TextStyle(color: Colors.white, fontSize: 15)),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(value: (points / nextCost).clamp(0.0, 1.0), minHeight: 8, color: c.accent, backgroundColor: Colors.white24),
            ),
          ] else
            const Text('Points are added after an administrator confirms your recycling.', style: TextStyle(color: Colors.white70, fontSize: 12.5)),
        ],
      ),
    );
  }

  // Compact row for the Recent activity list on Home
  Widget _recentRow(Map<String, dynamic> s) {
    final c = context.colors;
    final status = s['status'] as String;
    final qty = (s['quantity'] as num?)?.toInt() ?? 1;
    final category = (s['finalCategory'] ?? s['aiCategory']) as String?;
    final title = status == 'rejected' ? 'Item not clear' : (category == null ? 'Photo #${s['id']}' : '${prettyCategory(category)} x$qty');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconTile(status == 'rejected' ? Icons.close_rounded : Icons.eco_outlined, tone: status == 'rejected' ? Tone.danger : Tone.success, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(formatRelativeDay(s['submittedAt'] as String?), style: TextStyle(fontSize: 13.5, color: c.muted)),
                ],
              ),
            ),
            if (status == 'approved')
              Text('+${s['pointsAwarded'] ?? 0}', style: TextStyle(color: c.success, fontWeight: FontWeight.w800, fontSize: 18))
            else
              StatusChip(status == 'rejected' ? 'Rejected' : 'Waiting', tone: status == 'rejected' ? Tone.danger : Tone.warn),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final points = user?.pointsBalance ?? 0;
    final c = context.colors;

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
                      Text(_greeting(),
                          style: Theme.of(context).textTheme.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text('What will you recycle today?', style: TextStyle(color: c.muted)),
                    ],
                  ),
                ),
                widget.headerActions,
              ],
            ),
            const SizedBox(height: 18),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snap) => _hero(points, snap.hasData ? snap.data : null),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _quickAction(Icons.menu_book_outlined, 'Guide', Tone.info,
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RecyclingGuideScreen()))),
                _quickAction(Icons.place_outlined, 'Drop-off', Tone.success,
                    () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DropoffScreen()))),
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
                                _statColumn('${impact['itemsRecycled']}', 'items recycled', c.success),
                                _statColumn('${impact['approved']}', 'approved', c.success),
                                _statColumn('${impact['waiting']}', 'waiting', c.warn),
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
                      for (final s in recent) _recentRow(s),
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
