import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/community/admin_post_comments_screen.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/admin/widgets/grid_rows.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Admin moderation: see community posts and hide or restore them
class AdminCommunityPage extends StatefulWidget {
  const AdminCommunityPage({super.key});

  @override
  State<AdminCommunityPage> createState() => _AdminCommunityPageState();
}

class _AdminCommunityPageState extends State<AdminCommunityPage> {
  String _status = 'all';
  String _query = '';
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => _api.get('/admin/community/posts?status=$_status&limit=50');

  void _reload() => setState(() { _future = _load(); });

  Future<void> _run(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hide(Map<String, dynamic> post) async {
    final reason = await askReason(context, title: 'Hide this post', subtitle: 'The author is told the reason', confirmLabel: 'Hide');
    if (reason == null || !mounted) return;
    await _run(() => _api.post('/admin/community/posts/${post['id']}/hide', {'reason': reason}), 'Post hidden.');
  }

  Future<void> _unhide(Map<String, dynamic> post) =>
      _run(() => _api.post('/admin/community/posts/${post['id']}/unhide', {}), 'Post is visible again.');

  Future<void> _openComments(Map<String, dynamic> p) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: AdminPostCommentsScreen(postId: (p['id'] as num).toInt())),
    ));
    if (mounted) _reload();
  }

  void _openUser(Map<String, dynamic> author) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: UserDetailScreen(userId: (author['id'] as num).toInt())),
    ));
  }

  Widget _card(Map<String, dynamic> p) {
    final c = context.colors;
    final author = p['author'] as Map<String, dynamic>;
    final hidden = p['status'] == 'hidden';
    final content = (p['content'] as String?) ?? '';
    final imageUrl = p['imageUrl'] as String?;
    final reports = (p['reportCount'] as num?)?.toInt() ?? 0;
    final comments = (p['commentCount'] as num?)?.toInt() ?? 0;

    return AdminCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _openUser(author),
                child: Row(
                  children: [
                    LetterAvatar(name: '${author['name']}', url: author['avatarUrl'] as String?, radius: 26),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${author['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('${author['email']}', style: TextStyle(color: c.muted, fontSize: 13)),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              adminChip(context, hidden ? 'hidden' : 'visible'),
            ],
          ),
          const SizedBox(height: 18),
          if (content.isNotEmpty) Text(content, style: const TextStyle(fontSize: 15.5, height: 1.4)),
          if (imageUrl != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.network(
                imageUrl,
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => Container(height: 60, alignment: Alignment.center, color: c.surfaceAlt, child: const Text('Image preview unavailable')),
              ),
            ),
          ],
          if (hidden && p['hiddenReason'] != null) ...[
            const SizedBox(height: 10),
            Text('Hidden: ${p['hiddenReason']}', style: TextStyle(color: c.danger, fontSize: 13.5)),
          ],
          const SizedBox(height: 18),
          Divider(color: c.line),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.chat_bubble_outline, size: 20, color: c.muted),
              const SizedBox(width: 8),
              Text('$comments comments', style: TextStyle(color: c.muted)),
              if (reports > 0) ...[
                const SizedBox(width: 14),
                StatusChip('$reports ${reports == 1 ? 'report' : 'reports'}', tone: Tone.warn, icon: Icons.flag_outlined),
              ],
              const Spacer(),
              SoftButton('Comments', onPressed: () => _openComments(p)),
              const SizedBox(width: 10),
              hidden
                  ? SoftButton('Unhide', tone: SoftTone.success, onPressed: _busy ? null : () => _unhide(p))
                  : SoftButton('Hide', tone: SoftTone.danger, onPressed: _busy ? null : () => _hide(p)),
            ],
          ),
        ],
      ),
    );
  }

  bool _matches(Map<String, dynamic> p) {
    if (_query.isEmpty) return true;
    final a = p['author'] as Map<String, dynamic>;
    return '${p['content']} ${a['name']} ${a['email']}'.toLowerCase().contains(_query);
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: PillTabs<String>(
              items: const [('all', 'All'), ('visible', 'Visible'), ('hidden', 'Hidden')],
              value: _status,
              onChanged: (v) => setState(() {
                _status = v;
                _future = _load();
              }),
            ),
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>().where(_matches).toList();
              if (items.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.forum_outlined, title: 'No posts here'));
              return LayoutBuilder(builder: (context, box) {
                return EqualGrid(columns: box.maxWidth >= 900 ? 2 : 1, children: [for (final p in items) _card(p)]);
              });
            },
          ),
        ],
      ),
    );
  }
}
