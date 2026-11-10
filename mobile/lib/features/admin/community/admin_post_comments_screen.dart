import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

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
      builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: UserDetailScreen(userId: (author['id'] as num).toInt())),
    ));
  }

  Future<void> _run(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hide(Map<String, dynamic> c) async {
    final reason = await askReason(context, title: 'Hide this comment', subtitle: 'The author is told the reason', confirmLabel: 'Hide');
    if (reason == null || !mounted) return;
    await _run(() => _api.post('/admin/community/comments/${c['id']}/hide', {'reason': reason}), 'Comment hidden.');
  }

  Future<void> _unhide(Map<String, dynamic> c) =>
      _run(() => _api.post('/admin/community/comments/${c['id']}/unhide', {}), 'Comment is visible again.');

  Future<void> _delete(Map<String, dynamic> c) async {
    final reason = await askReason(context, title: 'Delete this comment', subtitle: 'The author is told the reason', confirmLabel: 'Delete');
    if (reason == null || !mounted) return;
    final ok = await askConfirm(
      context,
      title: 'Delete for good?',
      message: 'The comment and its replies are removed and cannot be restored.',
      confirmLabel: 'Delete',
      danger: true,
    );
    if (!ok) return;
    await _run(() => _api.post('/admin/community/comments/${c['id']}/delete', {'reason': reason}), 'Comment deleted.');
  }

  Widget _tile(Map<String, dynamic> c, {required bool reply}) {
    final colors = context.colors;
    final author = c['author'] as Map<String, dynamic>;
    final hidden = c['status'] == 'hidden';
    final replyTo = c['replyToName'] as String?;
    return Padding(
      padding: EdgeInsets.only(left: reply ? 44 : 0, bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 16, 18, 16),
        decoration: BoxDecoration(
          color: hidden ? colors.dangerSoft : context.scheme.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: hidden ? null : [BoxShadow(color: context.scheme.shadow.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _openUser(author),
                child: Row(
                  children: [
                    LetterAvatar(name: '${author['name']}', url: author['avatarUrl'] as String?, radius: 26),
                    const SizedBox(width: 14),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(child: Text('${author['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5))),
                              if (author['isActive'] != true) ...[const SizedBox(width: 8), adminChip(context, 'suspended')],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text.rich(TextSpan(children: [
                            if (replyTo != null) TextSpan(text: '@$replyTo ', style: TextStyle(color: context.scheme.primary)),
                            TextSpan(text: '${c['content']}'),
                          ]), style: TextStyle(color: colors.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (hidden && c['hiddenReason'] != null)
              Expanded(flex: 3, child: Text('Hidden: ${c['hiddenReason']}', style: TextStyle(color: colors.danger, fontSize: 13.5)))
            else
              const Spacer(flex: 3),
            SoftButton('Delete', tone: SoftTone.danger, onPressed: _busy ? null : () => _delete(c)),
            const SizedBox(width: 10),
            hidden
                ? SoftButton('Unhide', tone: SoftTone.success, onPressed: _busy ? null : () => _unhide(c))
                : SoftButton('Hide', onPressed: _busy ? null : () => _hide(c)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final author = (_data?['post'] as Map<String, dynamic>?)?['author'] as Map<String, dynamic>?;
    return AdminPage(
      title: 'Comments',
      subtitle: author == null ? null : 'on a post by ${author['name']}',
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data == null
              ? ErrorState(_error ?? 'Could not load the comments', onRetry: _load)
              : _content(),
    );
  }

  Widget _content() {
    final post = _data!['post'] as Map<String, dynamic>;
    final comments = (_data!['comments'] as List).cast<Map<String, dynamic>>();
    final tops = comments.where((c) => c['parentId'] == null).toList();
    final repliesOf = <int, List<Map<String, dynamic>>>{};
    for (final c in comments.where((c) => c['parentId'] != null)) {
      repliesOf.putIfAbsent((c['parentId'] as num).toInt(), () => []).add(c);
    }
    final content = (post['content'] as String?)?.isNotEmpty == true ? '${post['content']}' : '(photo only)';

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
      children: [
        AdminCard(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(content, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              adminChip(context, '${post['status']}'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (comments.isEmpty)
          const Padding(padding: EdgeInsets.all(32), child: EmptyState(icon: Icons.chat_bubble_outline, title: 'No comments on this post')),
        for (final c in tops) ...[
          _tile(c, reply: false),
          for (final r in repliesOf[(c['id'] as num).toInt()] ?? <Map<String, dynamic>>[]) _tile(r, reply: true),
        ],
      ],
    );
  }
}
