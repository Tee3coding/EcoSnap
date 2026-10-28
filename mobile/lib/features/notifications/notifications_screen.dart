import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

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

  Future<void> _open(Map<String, dynamic> n) async {
    if (n['isRead'] == true) return;
    try {
      await _api.post('/me/notifications/${n['id']}/read', {});
    } on ApiException catch (_) {}
    if (mounted) _reload();
  }

  IconData _icon(String type) {
    switch (type) {
      case 'points_earned':
        return Icons.stars;
      case 'review_result':
        return Icons.cancel;
      case 'redemption':
        return Icons.card_giftcard;
      case 'tip':
        return Icons.lightbulb_outline;
      case 'under_review':
        return Icons.hourglass_top;
      default:
        return Icons.info_outline;
    }
  }

  Color _color(String type) {
    switch (type) {
      case 'points_earned':
        return Colors.green;
      case 'review_result':
        return Colors.red;
      case 'redemption':
        return Colors.purple;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [TextButton(onPressed: _markAll, child: const Text('Mark all read'))],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 160), Center(child: CircularProgressIndicator())],
              );
            }
            if (snap.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 120),
                  Center(child: Text('${snap.error}')),
                  const SizedBox(height: 8),
                  Center(child: FilledButton(onPressed: _reload, child: const Text('Retry'))),
                ],
              );
            }
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 120), Center(child: Text('No notifications yet'))],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final n = items[i];
                final unread = n['isRead'] != true;
                final type = n['type'] as String;
                return Card(
                  color: unread ? Theme.of(context).colorScheme.primaryContainer : null,
                  child: ListTile(
                    leading: Icon(_icon(type), color: _color(type)),
                    isThreeLine: true,
                    title: Text('${n['title']}',
                        style: TextStyle(fontWeight: unread ? FontWeight.bold : FontWeight.normal)),
                    subtitle: Text('${n['body']}\n${formatDate(n['createdAt'] as String?)}'),
                    trailing: unread
                        ? const Icon(Icons.circle, size: 10, color: Colors.red)
                        : null,
                    onTap: () => _open(n),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}