import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/community_refresh.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// The people you blocked, with a way to unblock them
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.get('/community/blocked');
      if (!mounted) return;
      setState(() {
        _items = (data['items'] as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  // The row disappears at once; it comes back only if the server says no
  Future<void> _unblock(Map<String, dynamic> u) async {
    final messenger = ScaffoldMessenger.of(context);
    final index = _items.indexOf(u);
    setState(() => _items.remove(u));
    messenger.showSnackBar(SnackBar(content: Text('${u['name']} is unblocked.')));
    try {
      await _api.post('/community/users/${u['id']}/unblock', {});
      communityRefresh.value++; // their posts come back in the feed
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _items.insert(index.clamp(0, _items.length), u));
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked people')),
      body: _loading
          ? const SkeletonList(rowHeight: 64)
          : _error != null
              ? ErrorState(_error!, onRetry: _load)
              : _items.isEmpty
                  ? const EmptyState(icon: Icons.block_outlined, title: 'Nobody blocked', hint: 'People you block will appear here.')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      children: [
                        for (final u in _items)
                          Card(
                            key: ValueKey(u['id']),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                              child: Row(
                                children: [
                                  UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}', radius: 26),
                                  const SizedBox(width: 16),
                                  Expanded(child: Text('${u['name']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(minimumSize: const Size(104, 44)),
                                    onPressed: () => _unblock(u),
                                    child: const Text('Unblock'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
    );
  }
}
