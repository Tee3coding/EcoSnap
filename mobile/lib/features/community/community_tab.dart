import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/community_refresh.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_search_screen.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/features/community/edit_post_dialog.dart';

class CommunityTab extends StatefulWidget {
  final int reloadToken;
  const CommunityTab({super.key, required this.reloadToken});

  @override
  State<CommunityTab> createState() => _CommunityTabState();
}

class _CommunityTabState extends State<CommunityTab> {
  String _filter = 'all';
  final List<Map<String, dynamic>> _items = [];
  bool _hasMore = false;
  int? _next;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _seq = 0; // the newest load wins: an older, slower answer is dropped

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _loadFirst();
    communityRefresh.addListener(_onRefresh);
  }

  @override
  void dispose() {
    communityRefresh.removeListener(_onRefresh);
    super.dispose();
  }

  // someone was blocked or unblocked: their posts must disappear or come back
  void _onRefresh() {
    if (mounted) _loadFirst(spinner: false);
  }

  @override
  void didUpdateWidget(CommunityTab old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) _loadFirst(spinner: false);
  }

  Future<void> _loadFirst({bool spinner = true}) async {
    final seq = ++_seq;
    if (spinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await _api.get('/community/posts?filter=$_filter&limit=10');
      if (!mounted || seq != _seq) return;
      setState(() {
        _items
          ..clear()
          ..addAll((data['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = data['hasMore'] == true;
        _next = (data['nextBefore'] as num?)?.toInt();
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted && seq == _seq) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    final seq = _seq; // dropped if the list was reloaded meanwhile
    setState(() {
      _loadingMore = true;
    });
    try {
      final data = await _api.get('/community/posts?filter=$_filter&limit=10&before=$_next');
      if (!mounted || seq != _seq) return;
      setState(() {
        _items.addAll((data['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = data['hasMore'] == true;
        _next = (data['nextBefore'] as num?)?.toInt();
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) {
        setState(() {
          _loadingMore = false;
        });
      }
    }
  }

  Future<void> _openPost(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: id)));
    if (mounted) _loadFirst(spinner: false);
  }

  Future<void> _openProfile(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id)));
    if (mounted && _filter == 'following') _loadFirst(spinner: false);
  }

  Future<void> _openSearch() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UserSearchScreen()));
    if (mounted) _loadFirst(spinner: false);
  }

  Future<void> _edit(Map<String, dynamic> post) async {
    final updated = await editPost(context, _api, post);
    if (updated == null || !mounted) return;
    setState(() {
      final i = _items.indexWhere((p) => p['id'] == post['id']);
      if (i >= 0) _items[i] = updated;
    });
  }

  Future<void> _delete(Map<String, dynamic> post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this post?'),
        content: const Text('Its comments will be deleted too.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.delete('/community/posts/${post['id']}');
      if (mounted) {
        setState(() {
          _items.removeWhere((p) => p['id'] == post['id']);
        });
      }
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: context.colors.surfaceAlt, borderRadius: BorderRadius.circular(99)),
            child: Row(
              children: [
                for (final e in const [('all', 'Everyone'), ('following', 'Following')])
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _filter = e.$1);
                        _loadFirst();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _filter == e.$1 ? context.scheme.surface : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                          boxShadow: _filter == e.$1 ? [BoxShadow(color: context.scheme.shadow.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))] : null,
                        ),
                        child: Text(e.$2, style: TextStyle(fontWeight: _filter == e.$1 ? FontWeight.w800 : FontWeight.w500, color: _filter == e.$1 ? context.scheme.primary : context.colors.muted)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const SkeletonList(rowHeight: 120);
    if (_error != null && _items.isEmpty) return ErrorState(_error!, onRetry: _loadFirst);
    final me = context.read<AuthProvider>().user?.id;
    return RefreshIndicator(
      onRefresh: () => _loadFirst(spinner: false),
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 60),
                EmptyState(
                  icon: _filter == 'following' ? Icons.people_outline : Icons.forum_outlined,
                  title: _filter == 'following' ? 'Nothing here yet' : 'No posts yet',
                  hint: _filter == 'following'
                      ? 'Follow people to see their posts here.'
                      : 'Be the first to share something!',
                  actionLabel: _filter == 'following' ? 'Find people' : null,
                  onAction: _filter == 'following' ? _openSearch : null,
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: _items.length + (_hasMore ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == _items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: _loadingMore
                        ? const Center(child: CircularProgressIndicator())
                        : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
                  );
                }
                final post = _items[i];
                final authorId = ((post['author'] as Map<String, dynamic>)['id'] as num).toInt();
                return PostCard(
                  post: post,
                  onOpen: () => _openPost((post['id'] as num).toInt()),
                  onAuthorTap: () => _openProfile(authorId),
                  onDelete: authorId == me ? () => _delete(post) : null,
                  onEdit: authorId == me ? () => _edit(post) : null,
                  onBlocked: () => _loadFirst(spinner: false),
                );
              },
            ),
    );
  }
}
