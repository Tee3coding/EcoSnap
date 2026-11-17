import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// Top recyclers by points earned from approved photos: a podium for the top three, then a list
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  String _period = 'week';
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      context.read<AuthProvider>().api.get('/community/leaderboard?period=$_period');

  void _openUser(Map<String, dynamic> u) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt())));

  Widget _podiumSpot(Map<String, dynamic>? u, int place, double height, Color color) {
    if (u == null) return const Expanded(child: SizedBox());
    final first = place == 1;
    return Expanded(
      child: InkWell(
        onTap: () => _openUser(u),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (first) const Icon(Icons.emoji_events, color: Color(0xFFF2A93B), size: 26),
            UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}', radius: first ? 32 : 26),
            const SizedBox(height: 6),
            Text('${u['name']}'.split(' ').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: u['isMe'] == true ? context.scheme.primary : null)),
            const SizedBox(height: 6),
            Container(
              height: height,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                children: [
                  Text('$place', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('${formatNumber((u['points'] as num).toInt())} pts', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'week', label: Text('This week')),
                  ButtonSegment(value: 'month', label: Text('This month')),
                  ButtonSegment(value: 'all', label: Text('All time')),
                ],
                selected: {_period},
                onSelectionChanged: (s) => setState(() {
                  _period = s.first;
                  _future = _load();
                }),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const SkeletonList();
                if (snap.hasError) return ErrorState('${snap.error}', onRetry: () => setState(() { _future = _load(); }));
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                final me = snap.data!['me'] as Map<String, dynamic>;
                final myRank = (me['rank'] as num?)?.toInt();
                Map<String, dynamic>? at(int i) => i < items.length ? items[i] : null;
                final rest = items.length > 3 ? items.sublist(3) : <Map<String, dynamic>>[];

                return Column(
                  children: [
                    Expanded(
                      child: items.isEmpty
                          ? const EmptyState(icon: Icons.emoji_events_outlined, title: 'No one yet', hint: 'Nobody has earned points in this period yet.')
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                              children: [
                                SizedBox(
                                  height: 276,
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      _podiumSpot(at(1), 2, 106, const Color(0xFFB8C2BC)),
                                      _podiumSpot(at(0), 1, 138, const Color(0xFFF2A93B)),
                                      _podiumSpot(at(2), 3, 88, const Color(0xFFC98A5B)),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (final u in rest)
                                  Card(
                                    color: u['isMe'] == true ? c.successSoft : null,
                                    child: ListTile(
                                      onTap: () => _openUser(u),
                                      leading: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(width: 26, child: Text('${u['rank']}', style: TextStyle(fontWeight: FontWeight.w800, color: c.muted))),
                                          const SizedBox(width: 8),
                                          UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}'),
                                        ],
                                      ),
                                      title: Text('${u['name']}${u['isMe'] == true ? ' (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                      trailing: Text('${formatNumber((u['points'] as num).toInt())} pts', style: TextStyle(fontWeight: FontWeight.w800, color: c.success)),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                      decoration: BoxDecoration(color: context.scheme.primary, borderRadius: BorderRadius.circular(20)),
                      child: SafeArea(
                        top: false,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(myRank == null ? 'No points in this period yet' : 'Your rank: #$myRank',
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.scheme.onPrimary)),
                            ),
                            Text('${formatNumber((me['points'] as num).toInt())} pts', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.scheme.onPrimary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
