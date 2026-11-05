import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/community/admin_post_comments_screen.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// Admin moderation: see community posts and hide or restore them
class AdminCommunityPage extends StatefulWidget {
  const AdminCommunityPage({super.key});

  @override
  State<AdminCommunityPage> createState() => _AdminCommunityPageState();
}

class _AdminCommunityPageState extends State<AdminCommunityPage> {
  String _status = 'all';
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => _api.get('/admin/community/posts?status=$_status&limit=50');

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
      if (mounted) _reload();
    } on ApiException catch (e) {
      if (e.status == 401) {
        if (mounted) await context.read<AuthProvider>().logout();
      } else {
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _hide(Map<String, dynamic> post) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hide this post'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 255,
          decoration: const InputDecoration(
            labelText: 'Reason (shown to the author)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Hide')),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    if (reason.length < 3) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please give a reason (at least 3 characters).')));
      return;
    }
    await _run(() => _api.post('/admin/community/posts/${post['id']}/hide', {'reason': reason}), 'Post hidden.');
  }

  Future<void> _unhide(Map<String, dynamic> post) =>
      _run(() => _api.post('/admin/community/posts/${post['id']}/unhide', {}), 'Post is visible again.');

  Future<void> _openComments(Map<String, dynamic> p) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AdminPostCommentsScreen(postId: (p['id'] as num).toInt()),
    ));
    if (mounted) _reload();
  }

  void _openUser(Map<String, dynamic> author) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => UserDetailScreen(userId: (author['id'] as num).toInt()),
    ));
  }

  Widget _card(Map<String, dynamic> p) {
    final author = p['author'] as Map<String, dynamic>;
    final hidden = p['status'] == 'hidden';
    final content = (p['content'] as String?) ?? '';
    final imageUrl = p['imageUrl'] as String?;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(url: author['avatarUrl'] as String?, name: '${author['name']}', radius: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: InkWell(
                    onTap: () => _openUser(author),
                    child: Text('${author['name']} (${author['email']})',
                        style: const TextStyle(fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                  ),
                ),
                Text(hidden ? 'Hidden' : 'Visible',
                    style: TextStyle(color: hidden ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(formatDate(p['createdAt'] as String?), style: const TextStyle(color: Colors.grey)),
                ),
                TextButton.icon(
                  onPressed: () => _openComments(p),
                  icon: const Icon(Icons.chat_bubble_outline, size: 18),
                  label: Text('${p['commentCount']} comments'),
                ),
              ],
            ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(content),
            ],
            if (imageUrl != null) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  imageUrl,
                  height: 160,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => Container(
                    height: 60,
                    alignment: Alignment.center,
                    color: Colors.black12,
                    child: const Text('Image preview unavailable'),
                  ),
                ),
              ),
            ],
            if (hidden && p['hiddenReason'] != null) ...[
              const SizedBox(height: 8),
              Text('Reason: ${p['hiddenReason']}', style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: hidden
                  ? OutlinedButton.icon(
                      onPressed: _busy ? null : () => _unhide(p),
                      icon: const Icon(Icons.visibility),
                      label: const Text('Show again'),
                    )
                  : OutlinedButton.icon(
                      onPressed: _busy ? null : () => _hide(p),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                      icon: const Icon(Icons.visibility_off),
                      label: const Text('Hide'),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('Community', style: Theme.of(context).textTheme.headlineSmall),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'all', label: Text('All')),
                  ButtonSegment(value: 'visible', label: Text('Visible')),
                  ButtonSegment(value: 'hidden', label: Text('Hidden')),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() {
                  _status = s.first;
                  _future = _load();
                }),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${snap.error}'),
                            const SizedBox(height: 8),
                            FilledButton(onPressed: _reload, child: const Text('Retry')),
                          ],
                        ),
                      );
                    }
                    final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                    if (items.isEmpty) return const Center(child: Text('No posts here'));
                    return ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, i) => _card(items[i]),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
