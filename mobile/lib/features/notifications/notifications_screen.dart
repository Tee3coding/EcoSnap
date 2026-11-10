import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/notifications/notification_settings_screen.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<Map<String, dynamic>> _future;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => _api.get('/me/notifications?limit=50');

  Future<void> _reload() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _markAll() async {
    try {
      await _api.post('/me/notifications/read-all', {});
    } on ApiException catch (_) {}
    if (mounted) _reload();
  }

  // Marks the notification as read and opens what it is about (a post or a profile)
  Future<void> _open(Map<String, dynamic> n) async {
    if (n['isRead'] != true) {
      try {
        await _api.post('/me/notifications/${n['id']}/read', {});
      } on ApiException catch (_) {}
    }
    if (!mounted) return;

    final type = n['relatedType'] as String?;
    final id = (n['relatedId'] as num?)?.toInt();
    await openNotificationTarget(type, id);
    if (mounted) _reload();
  }

  IconData _icon(String type) {
    switch (type) {
      case 'points_earned':
        return Icons.star_outline_rounded;
      case 'review_result':
        return Icons.close_rounded;
      case 'redemption':
        return Icons.card_giftcard;
      case 'tip':
        return Icons.lightbulb_outline;
      case 'under_review':
        return Icons.hourglass_top;
      case 'new_follower':
        return Icons.person_add_alt_1;
      case 'new_post':
        return Icons.article_outlined;
      case 'post_comment':
        return Icons.chat_bubble_outline;
      case 'comment_reply':
        return Icons.reply;
      default:
        return Icons.info_outline;
    }
  }

  Tone _tone(String type) {
    switch (type) {
      case 'points_earned':
        return Tone.success;
      case 'review_result':
        return Tone.danger;
      case 'redemption':
        return Tone.accent;
      case 'new_follower':
      case 'post_comment':
      case 'comment_reply':
        return Tone.info;
      case 'new_post':
        return Tone.success;
      default:
        return Tone.neutral;
    }
  }

  Widget _tile(Map<String, dynamic> n) {
    final unread = n['isRead'] != true;
    final type = n['type'] as String;
    final c = context.colors;
    return Card(
      color: unread ? c.successSoft.withValues(alpha: 0.6) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: () => _open(n),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(_icon(type), tone: _tone(type), size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${n['title']}', style: TextStyle(fontSize: 16, fontWeight: unread ? FontWeight.w800 : FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('${n['body']}', style: TextStyle(fontSize: 14, color: c.muted, height: 1.35)),
                    const SizedBox(height: 4),
                    Text(formatRelativeDay(n['createdAt'] as String?).replaceFirst('Today, ', ''), style: TextStyle(fontSize: 12.5, color: c.faint)),
                  ],
                ),
              ),
              if (unread) Padding(padding: const EdgeInsets.only(left: 8, top: 4), child: Icon(Icons.circle, size: 11, color: c.danger)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Notification settings',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen())),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList(rowHeight: 84);
            if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 60), EmptyState(icon: Icons.notifications_none, title: 'No notifications yet', hint: 'Updates about your points, vouchers and community show up here.')],
              );
            }
            final c = context.colors;
            final now = DateTime.now();
            bool isToday(Map<String, dynamic> n) {
              final d = DateTime.tryParse('${n['createdAt']}')?.toLocal();
              return d != null && d.year == now.year && d.month == now.month && d.day == now.day;
            }
            final today = [for (final n in items) if (isToday(n)) n];
            final earlier = [for (final n in items) if (!isToday(n)) n];
            Widget group(String label, List<Map<String, dynamic>> list) => list.isEmpty
                ? const SizedBox.shrink()
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 6), child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: c.muted))),
                    for (final n in list) _tile(n),
                  ]);
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              children: [
                Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _markAll, child: const Text('Mark all read', style: TextStyle(fontWeight: FontWeight.w800)))),
                group('Today', today),
                group('Earlier', earlier),
              ],
            );
          },
        ),
      ),
    );
  }
}
