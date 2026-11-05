import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// Admin view of every comment on one post: read, hide, delete, and open the author's account
class AdminPostCommentsScreen extends StatefulWidget {
  final int postId;
  const AdminPostCommentsScreen({super.key, required this.postId});

  @override
  State<AdminPostCommentsScreen> createState() => _AdminPostCommentsScreenState();
}

class _AdminPostCommentsScreenState extends State<AdminPostCommentsScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool spinner = true}) async {
    if (spinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await _api.get('/admin/community/posts/${widget.postId}/comments');
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _error = null;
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

  void _openUser(Map<String, dynamic> author) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => UserDetailScreen(userId: (author['id'] as num).toInt()),
    ));
  }

  Future<String?> _askReason(String title, String action) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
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
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: Text(action)),
        ],
      ),
    );
    if (reason == null || !mounted) return null;
    if (reason.length < 3) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please give a reason (at least 3 characters).')));
      return null;
    }
    return reason;
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
      if (mounted) await _load(spinner: false);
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

  Future<void> _hide(Map<String, dynamic> c) async {
    final reason = await _askReason('Hide this comment', 'Hide');
    if (reason == null) return;
    await _run(() => _api.post('/admin/community/comments/${c['id']}/hide', {'reason': reason}), 'Comment hidden.');
  }

  Future<void> _unhide(Map<String, dynamic> c) =>
      _run(() => _api.post('/admin/community/comments/${c['id']}/unhide', {}), 'Comment is visible again.');

  Future<void> _delete(Map<String, dynamic> c) async {
    final reason = await _askReason('Delete this comment', 'Delete');
    if (reason == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete for good?'),
        content: const Text('The comment and its replies are removed and cannot be restored.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => _api.post('/admin/community/comments/${c['id']}/delete', {'reason': reason}), 'Comment deleted.');
  }

  Widget _tile(Map<String, dynamic> c, {required bool reply}) {
    final author = c['author'] as Map<String, dynamic>;
    final hidden = c['status'] == 'hidden';
    final replyTo = c['replyToName'] as String?;
    return Padding(
      padding: EdgeInsets.only(left: reply ? 32 : 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _openUser(author),
                      child: Row(
                        children: [
                          UserAvatar(url: author['avatarUrl'] as String?, name: author['name'] as String, radius: 16),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${author['name']}',
                                    style: const TextStyle(fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                                Text('${author['email']}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (author['isActive'] != true)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Text('Suspended', style: TextStyle(color: Colors.red)),
                    ),
                  Text(hidden ? 'Hidden' : 'Visible',
                      style: TextStyle(color: hidden ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 8),
              Text.rich(TextSpan(children: [
                if (replyTo != null)
                  TextSpan(text: '@$replyTo ', style: const TextStyle(color: Colors.blue)),
                TextSpan(text: '${c['content']}'),
              ])),
              const SizedBox(height: 4),
              Text(formatDate(c['createdAt'] as String?), style: const TextStyle(fontSize: 12, color: Colors.grey)),
              if (hidden && c['hiddenReason'] != null)
                Text('Reason: ${c['hiddenReason']}', style: const TextStyle(color: Colors.red, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () => _openUser(author),
                    icon: const Icon(Icons.person_outline, size: 18),
                    label: const Text('View user'),
                  ),
                  if (hidden)
                    TextButton.icon(
                      onPressed: _busy ? null : () => _unhide(c),
                      icon: const Icon(Icons.visibility, size: 18),
                      label: const Text('Show again'),
                    )
                  else
                    TextButton.icon(
                      onPressed: _busy ? null : () => _hide(c),
                      icon: const Icon(Icons.visibility_off, size: 18),
                      label: const Text('Hide'),
                    ),
                  TextButton.icon(
                    onPressed: _busy ? null : () => _delete(c),
                    style: TextButton.styleFrom(foregroundColor: Colors.red),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Comments on post #${widget.postId}'),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: () => _load())],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error ?? 'Could not load the comments'),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _content(),
    );
  }

  Widget _content() {
    final post = _data!['post'] as Map<String, dynamic>;
    final author = post['author'] as Map<String, dynamic>;
    final comments = (_data!['comments'] as List).cast<Map<String, dynamic>>();
    final tops = comments.where((c) => c['parentId'] == null).toList();
    final repliesOf = <int, List<Map<String, dynamic>>>{};
    for (final c in comments.where((c) => c['parentId'] != null)) {
      repliesOf.putIfAbsent((c['parentId'] as num).toInt(), () => []).add(c);
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.article_outlined),
                title: Text('Post by ${author['name']}'),
                subtitle: Text((post['content'] as String?)?.isNotEmpty == true
                    ? '${post['content']}'
                    : '(photo only)', maxLines: 3, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(height: 8),
            Text('${comments.length} comments', style: Theme.of(context).textTheme.titleMedium),
            if (comments.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No comments on this post'))),
            for (final c in tops) ...[
              _tile(c, reply: false),
              for (final r in repliesOf[(c['id'] as num).toInt()] ?? <Map<String, dynamic>>[]) _tile(r, reply: true),
            ],
          ],
        ),
      ),
    );
  }
}
