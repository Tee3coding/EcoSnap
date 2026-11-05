import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/edit_profile_screen.dart';
import 'package:ecosnap/features/community/follow_button.dart';
import 'package:ecosnap/features/community/follow_list_screen.dart';
import 'package:ecosnap/features/community/post_card.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/edit_post_dialog.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// An Instagram-style profile: picture, counts (posts, followers, following), and posts.
// Used for the Profile tab (own: true) and for other residents' profiles.
class ProfileView extends StatefulWidget {
  final int userId;
  final bool own;
  final int reloadToken;
  final List<Widget> extra; // account details shown under the header (own profile only)

  const ProfileView({
    super.key,
    required this.userId,
    this.own = false,
    this.reloadToken = 0,
    this.extra = const [],
  });

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  static const _genderLabels = {
    'male': 'Male',
    'female': 'Female',
    'other': 'Other',
    'prefer_not_to_say': 'Prefer not to say',
  };

  Map<String, dynamic>? _profile;
  final List<Map<String, dynamic>> _posts = [];
  bool _hasMore = false;
  int? _next;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProfileView old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken || old.userId != widget.userId) _load(spinner: false);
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
        _api.get('/community/users/${widget.userId}'),
        _api.get('/community/users/${widget.userId}/posts?limit=10'),
      ]);
      if (!mounted) return;
      final posts = res[1];
      setState(() {
        _profile = res[0]['profile'] as Map<String, dynamic>;
        _posts
          ..clear()
          ..addAll((posts['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = posts['hasMore'] == true;
        _next = (posts['nextBefore'] as num?)?.toInt();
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
      final data = await _api.get('/community/users/${widget.userId}/posts?limit=10&before=$_next');
      if (!mounted) return;
      setState(() {
        _posts.addAll((data['items'] as List).cast<Map<String, dynamic>>());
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

  Future<void> _openList(String mode) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FollowListScreen(
        userId: widget.userId,
        mode: mode,
        title: mode == 'followers' ? 'Followers' : 'Following',
      ),
    ));
    if (mounted) _load(spinner: false);
  }

  Future<void> _edit() async {
    final auth = context.read<AuthProvider>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const EditProfileScreen()));
    await auth.refreshUser(); // keeps the name on the Home tab up to date
    if (mounted) _load(spinner: false);
  }

  Future<void> _openPost(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: id)));
    if (mounted) _load(spinner: false);
  }

  Future<void> _editPost(Map<String, dynamic> post) async {
    final updated = await editPost(context, _api, post);
    if (updated == null || !mounted) return;
    setState(() {
      final i = _posts.indexWhere((p) => p['id'] == post['id']);
      if (i >= 0) _posts[i] = updated;
    });
  }

  Future<void> _deletePost(Map<String, dynamic> post) async {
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
          _posts.removeWhere((p) => p['id'] == post['id']);
          final count = (_profile!['postsCount'] as num).toInt();
          _profile!['postsCount'] = count > 0 ? count - 1 : 0;
        });
      }
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _stat(String label, int value, {VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Map<String, dynamic> p) {
    final name = p['name'] as String;
    final bio = (p['bio'] as String?) ?? '';
    final location = (p['location'] as String?) ?? '';
    final age = p['age'];
    final gender = p['gender'] as String?;
    final isMe = p['isMe'] == true;

    final privateBits = <String>[
      if (age != null) '$age years old',
      if (gender != null) _genderLabels[gender] ?? gender,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            UserAvatar(url: p['avatarUrl'] as String?, name: name, radius: 44),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                children: [
                  _stat('Posts', (p['postsCount'] as num).toInt()),
                  _stat('Followers', (p['followersCount'] as num).toInt(), onTap: () => _openList('followers')),
                  _stat('Following', (p['followingCount'] as num).toInt(), onTap: () => _openList('following')),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(bio),
        ],
        if (location.isNotEmpty) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
              const SizedBox(width: 4),
              Text(location, style: const TextStyle(color: Colors.grey)),
            ],
          ),
        ],
        if (isMe && privateBits.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('Only you can see: ${privateBits.join(', ')}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ],
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: isMe
              ? (widget.own
                  ? OutlinedButton.icon(
                      onPressed: _edit,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit profile'),
                    )
                  : const SizedBox.shrink())
              : FollowButton(
                  userId: (p['id'] as num).toInt(),
                  name: name,
                  isFollowing: p['isFollowing'] == true,
                  followsYou: p['followsYou'] == true,
                  onChanged: (data) => setState(() {
                    p['isFollowing'] = data['isFollowing'];
                    p['followersCount'] = data['followersCount'];
                  }),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final p = _profile;
    if (p == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'Could not load this profile', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _load(spinner: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          _header(p),
          if (widget.extra.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...widget.extra,
          ],
          const SizedBox(height: 20),
          Text('Posts', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_posts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No posts yet')),
            )
          else
            for (final post in _posts)
              PostCard(
                post: post,
                onOpen: () => _openPost((post['id'] as num).toInt()),
                onDelete: widget.own ? () => _deletePost(post) : null,
                onEdit: widget.own ? () => _editPost(post) : null,
              ),
          if (_hasMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: _loadingMore
                  ? const Center(child: CircularProgressIndicator())
                  : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}
