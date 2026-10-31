import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_row_tile.dart';

// Followers or following of a resident. Each row has Follow / Follow back / Following.
class FollowListScreen extends StatefulWidget {
  final int userId;
  final String mode; // 'followers' or 'following'
  final String title;
  const FollowListScreen({super.key, required this.userId, required this.mode, required this.title});

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context
      .read<AuthProvider>()
      .api
      .get('/community/users/${widget.userId}/${widget.mode}?limit=100');

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: RefreshIndicator(
        onRefresh: _reload,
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
                  Center(child: FilledButton(onPressed: _reload, child: const Text('Retry'))),
                ],
              );
            }
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text(widget.mode == 'followers' ? 'No followers yet' : 'Not following anyone yet')),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final u = items[i];
                return UserRowTile(
                  user: u,
                  onTap: u['isMe'] == true
                      ? () {}
                      : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt()))),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
