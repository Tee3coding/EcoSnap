import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// Top recyclers by points earned from approved photos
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

  Widget _rank(int rank) {
    const medals = {1: Colors.amber, 2: Colors.blueGrey, 3: Colors.brown};
    final color = medals[rank];
    return SizedBox(
      width: 32,
      child: color == null
          ? Text('$rank', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold))
          : Icon(Icons.emoji_events, color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<String>(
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
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${snap.error}'),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: () => setState(() => _future = _load()), child: const Text('Retry')),
                    ]),
                  );
                }
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                final me = snap.data!['me'] as Map<String, dynamic>;
                final myRank = (me['rank'] as num?)?.toInt();
                return Column(
                  children: [
                    Card(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      child: ListTile(
                        leading: const Icon(Icons.person_pin_circle_outlined),
                        title: Text(myRank == null ? 'You have no points in this period yet' : 'Your rank: #$myRank'),
                        trailing: Text('${me['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                    Expanded(
                      child: items.isEmpty
                          ? const Center(child: Text('No one has earned points in this period yet'))
                          : ListView(
                              padding: const EdgeInsets.all(16),
                              children: [
                                for (final u in items)
                                  Card(
                                    color: u['isMe'] == true ? Theme.of(context).colorScheme.primaryContainer : null,
                                    child: ListTile(
                                      leading: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _rank((u['rank'] as num).toInt()),
                                          const SizedBox(width: 8),
                                          UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}'),
                                        ],
                                      ),
                                      title: Text('${u['name']}${u['isMe'] == true ? ' (you)' : ''}'),
                                      trailing: Text('${u['points']} pts', style: const TextStyle(fontWeight: FontWeight.bold)),
                                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                          builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt()))),
                                    ),
                                  ),
                              ],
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
