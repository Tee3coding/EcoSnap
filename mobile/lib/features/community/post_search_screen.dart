import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Search post text, including #hashtags. Opened from the search icon or by tapping a hashtag.
class PostSearchScreen extends StatefulWidget {
  final String initialQuery;
  const PostSearchScreen({super.key, this.initialQuery = ''});

  @override
  State<PostSearchScreen> createState() => _PostSearchScreenState();
}

class _PostSearchScreenState extends State<PostSearchScreen> {
  late final TextEditingController _query = TextEditingController(text: widget.initialQuery);
  final List<Map<String, dynamic>> _items = [];
  bool _loading = false;
  bool _searched = false;
  bool _hasMore = false;
  int? _next;
  String? _error;
  String _term = '';

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _search());
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _search({bool more = false}) async {
    final term = more ? _term : _query.text.trim();
    if (term.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _term = term;
        _items.clear();
        _searched = true;
      }
    });
    try {
      final q = 'search=${Uri.encodeQueryComponent(term)}&limit=15${more && _next != null ? '&before=$_next' : ''}';
      final data = await _api.get('/community/posts?$q');
      if (!mounted) return;
      setState(() {
        _items.addAll((data['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = data['hasMore'] == true;
        _next = (data['nextBefore'] as num?)?.toInt();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _query,
          autofocus: widget.initialQuery.isEmpty,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(hintText: 'Search posts or #hashtags', border: InputBorder.none),
          onSubmitted: (_) => _search(),
        ),
        actions: [IconButton(icon: const Icon(Icons.search), onPressed: () => _search())],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (!_searched) return const EmptyState(icon: Icons.tag, title: 'Search posts', hint: 'Type a word or a #hashtag.');
    if (_items.isEmpty && _loading) return const SkeletonList(rowHeight: 120);
    if (_error != null && _items.isEmpty) return ErrorState(_error!, onRetry: _search);
    if (_items.isEmpty) return EmptyState(icon: Icons.search_off, title: 'No posts found', hint: 'Nothing matches "$_term".');
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _items.length) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : OutlinedButton(onPressed: () => _search(more: true), child: const Text('Load more')),
          );
        }
        final post = _items[i];
        final authorId = ((post['author'] as Map<String, dynamic>)['id'] as num).toInt();
        return PostCard(
          post: post,
          onOpen: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: (post['id'] as num).toInt()))),
          onAuthorTap: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: authorId))),
          onBlocked: () => _search(),
        );
      },
    );
  }
}
