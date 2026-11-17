import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/shared/utils/recent_searches.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Search post text, including #hashtags. Opened from the search icon or by tapping a hashtag.
// Before typing it shows the recent searches (newest first, at most 8) and trending hashtags.
class PostSearchScreen extends StatefulWidget {
  final String initialQuery;
  const PostSearchScreen({super.key, this.initialQuery = ''});

  @override
  State<PostSearchScreen> createState() => _PostSearchScreenState();
}

class _PostSearchScreenState extends State<PostSearchScreen> {
  late final RecentSearches _recent = RecentSearches('recent_post_searches_${context.read<AuthProvider>().user?.id}'); // one list per account

  late final TextEditingController _query = TextEditingController(text: widget.initialQuery);
  final List<Map<String, dynamic>> _items = [];
  List<String> _recents = [];
  List<String> _trending = [];
  bool _loading = false;
  bool _searched = false;
  int _seq = 0; // each new search replaces the older one
  bool _hasMore = false;
  int? _next;
  String? _error;
  String _term = '';

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _recent.load().then((v) {
      if (mounted) setState(() => _recents = v);
    });
    _api.get('/community/trending').then((d) {
      if (mounted) setState(() => _trending = [for (final h in (d['hashtags'] as List)) '${(h as Map)['tag']}']);
    }).catchError((_) {});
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
    final seq = more ? _seq : ++_seq;
    setState(() {
      _loading = true;
      _error = null;
      if (!more) {
        _term = term;
        _items.clear();
        _searched = true;
      }
    });
    if (!more) _recent.add(term).then((v) {
      if (mounted) setState(() => _recents = v);
    });
    try {
      final q = 'search=${Uri.encodeQueryComponent(term)}&limit=15${more && _next != null ? '&before=$_next' : ''}';
      final data = await _api.get('/community/posts?$q');
      if (!mounted || seq != _seq) return; // a newer search started: these results are old
      setState(() {
        _items.addAll((data['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = data['hasMore'] == true;
        _next = (data['nextBefore'] as num?)?.toInt();
      });
    } on ApiException catch (e) {
      if (mounted && seq == _seq) setState(() => _error = e.message);
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  void _use(String term) {
    _query.text = term;
    _query.selection = TextSelection.collapsed(offset: term.length);
    _search();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _query,
            autofocus: widget.initialQuery.isEmpty,
            textInputAction: TextInputAction.search,
            onChanged: (v) => setState(() {
              if (v.trim().isEmpty) _searched = false; // back to recent searches
            }),
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Search posts or #hashtags',
              filled: true,
              fillColor: c.surfaceAlt,
              prefixIcon: Icon(Icons.search, color: c.muted),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.scheme.primary, width: 1.5)),
            ),
          ),
        ),
      ),
      body: _body(),
    );
  }

  // Recent searches and trending hashtags, shown before anything is typed
  Widget _start() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        if (_recents.isNotEmpty) ...[
          const Padding(padding: EdgeInsets.only(top: 8, bottom: 4), child: Text('Recent', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          for (final r in _recents)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _use(r),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(Icons.history, color: c.faint),
                    const SizedBox(width: 16),
                    Expanded(child: Text(r, style: const TextStyle(fontSize: 16))),
                    IconButton(
                      icon: Icon(Icons.close, color: c.faint),
                      tooltip: 'Remove',
                      onPressed: () => _recent.remove(r).then((v) {
                        if (mounted) setState(() => _recents = v);
                      }),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
        ],
        const Padding(padding: EdgeInsets.only(top: 8, bottom: 12), child: Text('Trending', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        if (_trending.isEmpty)
          Text('Hashtags people use in posts show up here.', style: TextStyle(color: c.muted))
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final t in _trending)
                ActionChip(
                  label: Text(t, style: TextStyle(color: context.scheme.primary, fontWeight: FontWeight.w700)),
                  backgroundColor: context.scheme.primaryContainer,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  onPressed: () => _use(t),
                ),
            ],
          ),
      ],
    );
  }

  Widget _body() {
    if (!_searched) return _start();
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
