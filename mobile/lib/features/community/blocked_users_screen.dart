import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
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
          if (snap.connectionState != ConnectionState.done) return const SkeletonList(rowHeight: 64);
          if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
          final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
          if (items.isEmpty) return const EmptyState(icon: Icons.block_outlined, title: 'Nobody blocked', hint: 'People you block will appear here.');
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final u in items)
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    leading: UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}'),
                    title: Text('${u['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(96, 38)), onPressed: () => _unblock(u), child: const Text('Unblock')),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
