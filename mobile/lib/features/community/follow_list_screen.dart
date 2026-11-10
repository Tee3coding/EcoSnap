import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_row_tile.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Followers or following of a resident. Each row has Follow / Follow back / Following.
class FollowListScreen extends StatefulWidget {
  final int userId;
  final String mode; // 'followers' or 'following'
  final String title;
  final String? name; // whose lists these are, shown in the app bar
  const FollowListScreen({super.key, required this.userId, required this.mode, required this.title, this.name});

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  late Future<Map<String, dynamic>> _future;
  late String _mode = widget.mode;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context
      .read<AuthProvider>()
      .api
      .get('/community/users/${widget.userId}/$_mode?limit=100');

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.name ?? widget.title)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: context.colors.surfaceAlt, borderRadius: BorderRadius.circular(99)),
            child: Row(children: [
              for (final e in const [('followers', 'Followers'), ('following', 'Following')])
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() {
                      _mode = e.$1;
                      _future = _load();
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _mode == e.$1 ? context.scheme.surface : Colors.transparent,
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: _mode == e.$1 ? [BoxShadow(color: context.scheme.shadow.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))] : null,
                      ),
                      child: Text(e.$2, style: TextStyle(fontWeight: _mode == e.$1 ? FontWeight.w800 : FontWeight.w500, color: _mode == e.$1 ? context.scheme.primary : context.colors.muted)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        Expanded(child: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList(rowHeight: 64);
            if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 60),
                  EmptyState(icon: Icons.people_outline, title: _mode == 'followers' ? 'No followers yet' : 'Not following anyone yet'),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final u = items[i];
                return UserRowTile(
                  user: u,
                  onTap: u['isMe'] == true
                      ? () {}
                      : () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt()))),
                );
              },
            );
          },
        ),
      ))]),
    );
  }
}
