import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/post_search_screen.dart';
import 'package:ecosnap/features/community/report_actions.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/hashtag_text.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class PostCard extends StatefulWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onOpen; // when null, the comment count is shown as plain text
  final VoidCallback? onAuthorTap;
  final VoidCallback? onDelete; // only given for the author's own posts
  final VoidCallback? onEdit; // only given for the author's own posts
  final VoidCallback? onBlocked; // called after the viewer blocks the author (the list should refresh)
  final bool searchable; // tapping a #hashtag opens a search for it

  const PostCard({
    super.key,
    required this.post,
    this.onOpen,
    this.onAuthorTap,
    this.onDelete,
    this.onEdit,
    this.onBlocked,
    this.searchable = true,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late bool _liked = widget.post['likedByMe'] == true;
  late int _likes = (widget.post['likeCount'] as num?)?.toInt() ?? 0;
  bool _liking = false;

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    if (old.post != widget.post) {
      _liked = widget.post['likedByMe'] == true;
      _likes = (widget.post['likeCount'] as num?)?.toInt() ?? 0;
    }
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<void> _toggleLike() async {
    if (_liking) return;
    final want = !_liked;
    setState(() {
      _liking = true;
      _liked = want; // show it at once, then correct it if the server says otherwise
      _likes += want ? 1 : -1;
    });
    try {
      final res = await _api.post('/community/posts/${widget.post['id']}/${want ? 'like' : 'unlike'}', {});
      if (mounted) {
        setState(() {
          _liked = res['liked'] == true;
          _likes = (res['likeCount'] as num).toInt();
          widget.post['likedByMe'] = _liked;
          widget.post['likeCount'] = _likes;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _liked = !want;
          _likes += want ? -1 : 1;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  void _openTag(String tag) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PostSearchScreen(initialQuery: tag)));
  }

  Future<void> _onMenu(String v, Map<String, dynamic> author) async {
    switch (v) {
      case 'edit':
        widget.onEdit?.call();
      case 'delete':
        widget.onDelete?.call();
      case 'report':
        await reportContent(context, _api, type: 'post', id: (widget.post['id'] as num).toInt());
      case 'block':
        final blocked = await blockUser(context, _api,
            userId: (author['id'] as num).toInt(), name: author['name'] as String);
        if (blocked) widget.onBlocked?.call();
    }
  }

  // Bottom sheet with what you can do to this post (replaces the small popup menu)
  Future<void> _openMenu(Map<String, dynamic> author) async {
    final name = author['name'] as String;
    final own = widget.post['isOwn'] == true;
    final c = context.colors;
    Widget row(IconData icon, String label, String value, {bool danger = false}) {
      return ListTile(
        leading: Icon(icon, color: danger ? c.danger : c.muted),
        title: Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: danger ? c.danger : null)),
        onTap: () => Navigator.pop(context, value),
      );
    }

    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onEdit != null) row(Icons.edit_outlined, 'Edit post', 'edit'),
              if (widget.onDelete != null) row(Icons.delete_outline, 'Delete post', 'delete', danger: true),
              if (!own) row(Icons.flag_outlined, 'Report post', 'report'),
              if (!own) row(Icons.block_outlined, 'Block $name', 'block', danger: true),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(backgroundColor: c.surfaceAlt, foregroundColor: ctx.scheme.onSurface),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice != null && mounted) await _onMenu(choice, author);
  }

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    final author = post['author'] as Map<String, dynamic>;
    final name = author['name'] as String;
    final content = (post['content'] as String?) ?? '';
    final imageUrl = post['imageUrl'] as String?;
    final comments = (post['commentCount'] as num?)?.toInt() ?? 0;
    final commentText = comments == 1 ? '1 comment' : '$comments comments';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: widget.onAuthorTap,
                  customBorder: const CircleBorder(),
                  child: UserAvatar(url: author['avatarUrl'] as String?, name: name),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: widget.onAuthorTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text.rich(TextSpan(
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                          children: [
                            TextSpan(text: timeAgo(post['createdAt'] as String?)),
                            if (post['editedAt'] != null)
                              const TextSpan(text: '  (edited)', style: TextStyle(fontSize: 10)),
                          ],
                        )),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'More',
                  icon: Icon(Icons.more_vert, color: context.colors.muted),
                  onPressed: () => _openMenu(author),
                ),
              ],
            ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 12),
              widget.searchable ? HashtagText(text: content, onTag: _openTag) : Text(content),
            ],
            if (imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
                  width: double.infinity,
                  height: 240,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
                  errorBuilder: (context, error, stack) => Container(
                    height: 120,
                    color: Colors.black12,
                    child: const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Divider(color: context.colors.line, height: 1),
            const SizedBox(height: 4),
            Row(
              children: [
                TextButton.icon(
                  onPressed: _toggleLike,
                  icon: Icon(_liked ? Icons.favorite : Icons.favorite_border, color: _liked ? context.colors.danger : context.colors.muted),
                  label: Text('$_likes', style: TextStyle(color: _liked ? context.colors.danger : context.colors.muted)),
                ),
                const SizedBox(width: 4),
                if (widget.onOpen != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: context.colors.muted),
                    onPressed: widget.onOpen,
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text('$comments'), // the feed shows only the count, as in the design
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(commentText, style: TextStyle(color: context.colors.muted)),
                  ),
                const Spacer(),
                if (widget.post['isOwn'] != true)
                  IconButton(
                    tooltip: 'Report',
                    icon: Icon(Icons.flag_outlined, color: context.colors.faint),
                    onPressed: () => reportContent(context, _api, type: 'post', id: (widget.post['id'] as num).toInt()),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
