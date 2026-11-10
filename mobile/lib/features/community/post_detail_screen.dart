import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/edit_post_dialog.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/report_actions.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/edit_text_dialog.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class PostDetailScreen extends StatefulWidget {
  final int postId;
  const PostDetailScreen({super.key, required this.postId});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  Map<String, dynamic>? _post;
  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _sendError;
  Map<String, dynamic>? _replyTo; // { id, name } of the comment being answered
  final _text = TextEditingController();
  final _focus = FocusNode();

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load({bool spinner = true}) async {
    if (spinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final res = await Future.wait([
        _api.get('/community/posts/${widget.postId}'),
        _api.get('/community/posts/${widget.postId}/comments'),
      ]);
      if (!mounted) return;
      setState(() {
        _post = res[0]['post'] as Map<String, dynamic>;
        _comments = (res[1]['comments'] as List).cast<Map<String, dynamic>>();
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

  void _startReply(Map<String, dynamic> comment) {
    final author = comment['author'] as Map<String, dynamic>;
    setState(() {
      _replyTo = {'id': comment['id'], 'name': author['name']};
    });
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _sending = true;
      _sendError = null;
    });
    try {
      await _api.post('/community/posts/${widget.postId}/comments', {
        'content': text,
        if (_replyTo != null) 'parentId': _replyTo!['id'],
      });
      _text.clear();
      if (mounted) {
        setState(() {
          _replyTo = null;
        });
      }
      await _load(spinner: false);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _sendError = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  Future<bool> _confirm(String title, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok == true && mounted;
  }

  Future<void> _deleteComment(Map<String, dynamic> comment) async {
    if (!await _confirm('Delete this comment?', 'Delete')) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.delete('/community/comments/${comment['id']}');
      if (mounted) await _load(spinner: false);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _editPost() async {
    final updated = await editPost(context, _api, _post!);
    if (updated == null || !mounted) return;
    setState(() {
      _post = updated;
    });
  }

  Future<void> _editComment(Map<String, dynamic> comment) async {
    final updated = await editText(context, _api,
        title: 'Edit comment',
        initial: '${comment['content']}',
        path: '/community/comments/${comment['id']}',
        resultKey: 'comment');
    if (updated == null || !mounted) return;
    await _load(spinner: false);
  }

  Future<void> _deletePost() async {
    if (!await _confirm('Delete this post?', 'Delete')) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await _api.delete('/community/posts/${widget.postId}');
      navigator.pop(true);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _likeComment(Map<String, dynamic> c) async {
    final want = c['likedByMe'] != true;
    final count = (c['likeCount'] as num?)?.toInt() ?? 0;
    setState(() {
      c['likedByMe'] = want;
      c['likeCount'] = count + (want ? 1 : -1);
    });
    try {
      final res = await _api.post('/community/comments/${c['id']}/${want ? 'like' : 'unlike'}', {});
      if (mounted) {
        setState(() {
          c['likedByMe'] = res['liked'] == true;
          c['likeCount'] = (res['likeCount'] as num).toInt();
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          c['likedByMe'] = !want;
          c['likeCount'] = count;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  void _openProfile(int id) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id)));
  }

  Widget _action(String label, VoidCallback onTap, {Color? color}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color ?? context.colors.muted)),
      ),
    );
  }

  Widget _commentTile(Map<String, dynamic> c, {required bool reply}) {
    final colors = context.colors;
    final author = c['author'] as Map<String, dynamic>;
    final name = author['name'] as String;
    final replyTo = c['replyToName'] as String?;
    final liked = c['likedByMe'] == true;
    return Padding(
      padding: EdgeInsets.only(left: reply ? 40 : 0, top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => _openProfile((author['id'] as num).toInt()),
            customBorder: const CircleBorder(),
            child: UserAvatar(url: author['avatarUrl'] as String?, name: name, radius: reply ? 14 : 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(color: context.scheme.surface, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5))),
                          const SizedBox(width: 8),
                          Text(timeAgo(c['createdAt'] as String?), style: TextStyle(fontSize: 11.5, color: colors.faint)),
                          if (c['editedAt'] != null) ...[
                            const SizedBox(width: 6),
                            Text('(edited)', style: TextStyle(fontSize: 10, color: colors.faint)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text.rich(TextSpan(children: [
                        if (replyTo != null) TextSpan(text: '@$replyTo ', style: TextStyle(color: context.scheme.primary, fontWeight: FontWeight.w600)),
                        TextSpan(text: '${c['content']}'),
                      ])),
                    ],
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _action('Reply', () => _startReply(c)),
                    if (c['isOwn'] == true) _action('Edit', () => _editComment(c)),
                    if (c['canDelete'] == true) _action('Delete', () => _deleteComment(c), color: colors.danger),
                    if (c['isOwn'] != true)
                      _action('Report', () => reportContent(context, _api, type: 'comment', id: (c['id'] as num).toInt())),
                    InkWell(
                      onTap: () => _likeComment(c),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(liked ? Icons.favorite : Icons.favorite_border, size: 16, color: liked ? colors.danger : colors.faint),
                            const SizedBox(width: 4),
                            Text('${c['likeCount'] ?? 0}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: liked ? colors.danger : colors.faint)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _composer() {
    return Material(
      color: context.scheme.surface,
      elevation: 6,
      child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_replyTo != null)
              Row(
                children: [
                  Expanded(child: Text('Replying to ${_replyTo!['name']}', style: TextStyle(color: context.colors.muted))),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _replyTo = null;
                    }),
                  ),
                ],
              ),
            if (_sendError != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(_sendError!, style: TextStyle(color: context.scheme.error)),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: InputDecoration(
                      hintText: 'Add a comment...',
                      counterText: '',
                      isDense: true,
                      filled: true,
                      fillColor: context.colors.surfaceAlt,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide(color: context.scheme.primary, width: 2)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  icon: _sending
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 20),
                  onPressed: _sending ? null : _send,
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
      appBar: AppBar(title: const Text('Post')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _post == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? 'This post is no longer available', textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _load, child: const Text('Retry')),
                      ],
                    ),
                  ),
                )
              : _content(),
    );
  }

  Widget _content() {
    final post = _post!;
    final author = post['author'] as Map<String, dynamic>;
    final isOwn = post['isOwn'] == true;
    return Column(
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(spinner: false),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                PostCard(
                  post: post,
                  onAuthorTap: () => _openProfile((author['id'] as num).toInt()),
                  onDelete: isOwn ? _deletePost : null,
                  onEdit: isOwn ? _editPost : null,
                  onBlocked: () => Navigator.of(context).pop(true), // leave a post by someone you blocked
                ),
                const SizedBox(height: 8),
                Text('Comments (${_comments.length})', style: Theme.of(context).textTheme.titleMedium),
                if (_comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('No comments yet. Start the conversation!'),
                  ),
                for (final c in _comments) ...[
                  _commentTile(c, reply: false),
                  for (final r in (c['replies'] as List).cast<Map<String, dynamic>>())
                    _commentTile(r, reply: true),
                ],
              ],
            ),
          ),
        ),
        _composer(),
      ],
    );
  }
}
