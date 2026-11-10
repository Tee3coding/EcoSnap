import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/edit_post_dialog.dart';
import 'package:ecosnap/features/community/edit_profile_screen.dart';
import 'package:ecosnap/features/community/follow_button.dart';
import 'package:ecosnap/features/community/follow_list_screen.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// An Instagram-style profile: ringed picture with the counts beside it, name and bio, one main button,
// and the posts as a three-column grid. Used for the Profile tab (own: true) and other residents' profiles.
// On the own profile a second tab holds the shortcuts ([menu]).
class ProfileView extends StatefulWidget {
  final int userId;
  final bool own;
  final int reloadToken;
  final Widget? menu; // own profile only: shown under the second tab icon
  final Widget? headerExtra; // own profile only: shown under the buttons (for example the points)
  final ValueChanged<String>? onName; // tells the screen the person's name once loaded

  const ProfileView({
    super.key,
    required this.userId,
    this.own = false,
    this.reloadToken = 0,
    this.menu,
    this.headerExtra,
    this.onName,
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
  int _tab = 0; // 0 = posts grid, 1 = menu (own profile)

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
        _api.get('/community/users/${widget.userId}/posts?limit=18'),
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
      widget.onName?.call(_profile!['name'] as String);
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
    setState(() => _loadingMore = true);
    try {
      final data = await _api.get('/community/users/${widget.userId}/posts?limit=18&before=$_next');
      if (!mounted) return;
      setState(() {
        _posts.addAll((data['items'] as List).cast<Map<String, dynamic>>());
        _hasMore = data['hasMore'] == true;
        _next = (data['nextBefore'] as num?)?.toInt();
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _openList(String mode) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FollowListScreen(userId: widget.userId, mode: mode, title: mode == 'followers' ? 'Followers' : 'Following', name: _profile?['name'] as String?),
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
    final ok = await confirmSheet(context, title: 'Delete this post?', message: 'Its comments will be deleted too.', confirmLabel: 'Delete', danger: true, icon: Icons.delete_outline);
    if (!ok || !mounted) return;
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

  // Long press on one of your own posts: edit or delete
  Future<void> _postMenu(Map<String, dynamic> post) async {
    final c = context.colors;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: Icon(Icons.edit_outlined, color: c.muted), title: const Text('Edit post', style: TextStyle(fontWeight: FontWeight.w600)), onTap: () => Navigator.pop(ctx, 'edit')),
            ListTile(leading: Icon(Icons.delete_outline, color: c.danger), title: Text('Delete post', style: TextStyle(fontWeight: FontWeight.w600, color: c.danger)), onTap: () => Navigator.pop(ctx, 'delete')),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == 'edit') await _editPost(post);
    if (choice == 'delete') await _deletePost(post);
  }

  Widget _stat(String label, int value, {VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Text('$value', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 13, color: context.colors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Map<String, dynamic> p) {
    final c = context.colors;
    final name = p['name'] as String;
    final bio = (p['bio'] as String?) ?? '';
    final location = (p['location'] as String?) ?? '';
    final isMe = p['isMe'] == true;
    final privateBits = <String>[
      if (p['age'] != null) '${p['age']} years old',
      if (p['gender'] != null) _genderLabels[p['gender']] ?? '${p['gender']}',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // picture inside a green-to-amber ring, like a story ring
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [context.scheme.primary, c.accent], begin: Alignment.topLeft, end: Alignment.bottomRight)),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, shape: BoxShape.circle),
                child: UserAvatar(url: p['avatarUrl'] as String?, name: name, radius: 40),
              ),
            ),
            const SizedBox(width: 10),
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
        Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        if (bio.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(bio, style: const TextStyle(height: 1.35))),
        if (location.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, size: 16, color: c.muted),
                const SizedBox(width: 4),
                Text(location, style: TextStyle(color: c.muted, fontSize: 13.5)),
              ],
            ),
          ),
        if (isMe && privateBits.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text('Only you can see: ${privateBits.join(', ')}', style: TextStyle(color: c.faint, fontSize: 12))),
        const SizedBox(height: 14),
        if (isMe)
          (widget.own
              ? Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(minimumSize: const Size(64, 42)),
                        onPressed: _edit,
                        child: const Text('Edit profile'),
                      ),
                    ),
                    if (widget.headerExtra != null) ...[const SizedBox(width: 10), widget.headerExtra!],
                  ],
                )
              : const SizedBox.shrink())
        else
          FollowButton(
            userId: (p['id'] as num).toInt(),
            name: name,
            isFollowing: p['isFollowing'] == true,
            followsYou: p['followsYou'] == true,
            onChanged: (data) => setState(() {
              p['isFollowing'] = data['isFollowing'];
              p['followersCount'] = data['followersCount'];
            }),
          ),
      ],
    );
  }

  // The two icons under the header; the selected one has a green line under it
  Widget _tabs() {
    final c = context.colors;
    Widget one(int i, IconData icon) => Expanded(
          child: InkWell(
            onTap: () => setState(() => _tab = i),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _tab == i ? context.scheme.primary : c.line, width: _tab == i ? 2.5 : 1))),
              child: Icon(icon, color: _tab == i ? context.scheme.primary : c.faint),
            ),
          ),
        );
    return Row(children: [one(0, Icons.grid_on_rounded), one(1, Icons.menu_rounded)]);
  }

  Widget _tile(Map<String, dynamic> post) {
    final c = context.colors;
    final url = post['imageUrl'] as String?;
    final text = (post['content'] as String?) ?? '';
    final likes = (post['likeCount'] as num?)?.toInt() ?? 0;
    final comments = (post['commentCount'] as num?)?.toInt() ?? 0;
    return InkWell(
      onTap: () => _openPost((post['id'] as num).toInt()),
      onLongPress: widget.own ? () => _postMenu(post) : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (url != null)
            Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: c.surfaceAlt, child: Icon(Icons.broken_image_outlined, color: c.faint)))
          else
            Container(
              color: c.surfaceAlt,
              padding: const EdgeInsets.all(8),
              alignment: Alignment.center,
              child: Text(text, maxLines: 5, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
          Positioned(
            left: 6,
            bottom: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.45), borderRadius: BorderRadius.circular(99)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.favorite, size: 12, color: Colors.white),
                    Text(' $likes   ', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    const Icon(Icons.chat_bubble, size: 11, color: Colors.white),
                    Text(' $comments', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    if (_posts.isEmpty) return const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: EmptyState(icon: Icons.grid_on_rounded, title: 'No posts yet'));
    return Column(
      children: [
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 3, crossAxisSpacing: 3),
          itemCount: _posts.length,
          itemBuilder: (_, i) => _tile(_posts[i]),
        ),
        if (_hasMore)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: _loadingMore ? const Center(child: CircularProgressIndicator()) : OutlinedButton(onPressed: _loadMore, child: const Text('Load more')),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final p = _profile;
    if (p == null) return ErrorState(_error ?? 'Could not load this profile', onRetry: _load);
    final showMenu = widget.own && widget.menu != null;

    return RefreshIndicator(
      onRefresh: () => _load(spinner: false),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
        children: [
          _header(p),
          const SizedBox(height: 14),
          if (showMenu) _tabs() else Divider(color: context.colors.line, height: 1),
          const SizedBox(height: 12),
          if (showMenu && _tab == 1) widget.menu! else _grid(),
        ],
      ),
    );
  }
}
