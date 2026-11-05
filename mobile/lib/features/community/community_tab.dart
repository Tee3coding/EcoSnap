import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/post_search_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_search_screen.dart';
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

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _loadFirst();
  }

  @override
  void didUpdateWidget(CommunityTab old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) _loadFirst(spinner: false);
  }

  Future<void> _loadFirst({bool spinner = true}) async {
    if (spinner) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final data = await _api.get('/community/posts?filter=$_filter&limit=10');
      if (!mounted) return;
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
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    setState(() {
      _loadingMore = true;
    });
    try {
      final data = await _api.get('/community/posts?filter=$_filter&limit=10&before=$_next');
      if (!mounted) return;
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
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'all', label: Text('Everyone')),
                    ButtonSegment(value: 'following', label: Text('Following')),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) {
                    setState(() {
                      _filter = s.first;
                    });
                    _loadFirst();
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Search posts and #hashtags',
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const PostSearchScreen())),
              ),
              IconButton(icon: const Icon(Icons.person_search), tooltip: 'Find people', onPressed: _openSearch),
            ],
          ),
        ),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!),
            const SizedBox(height: 8),
            FilledButton(onPressed: _loadFirst, child: const Text('Retry')),
          ],
        ),
      );
    }
    final me = context.read<AuthProvider>().user?.id;
    return RefreshIndicator(
      onRefresh: () => _loadFirst(spinner: false),
      child: _items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    _filter == 'following'
                        ? 'Follow people to see their posts here. Tap the search icon to find them.'
                        : 'No posts yet. Be the first to share something!',
                    textAlign: TextAlign.center,
                  ),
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
