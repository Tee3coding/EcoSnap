import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// The people you blocked, with a way to unblock them
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late Future<Map<String, dynamic>> _future;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _future = _api.get('/community/blocked');
  }

  void _reload() => setState(() => _future = _api.get('/community/blocked'));

  Future<void> _unblock(Map<String, dynamic> u) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/community/users/${u['id']}/unblock', {});
      messenger.showSnackBar(SnackBar(content: Text('${u['name']} is unblocked.')));
      if (mounted) _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked people')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${snap.error}'),
                const SizedBox(height: 8),
                FilledButton(onPressed: _reload, child: const Text('Retry')),
              ]),
            );
          }
          final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
          if (items.isEmpty) return const Center(child: Text('You have not blocked anyone'));
          return ListView(
            children: [
              for (final u in items)
                ListTile(
                  leading: UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}'),
                  title: Text('${u['name']}'),
                  trailing: OutlinedButton(onPressed: () => _unblock(u), child: const Text('Unblock')),
                ),
            ],
          );
        },
      ),
    );
  }
}
