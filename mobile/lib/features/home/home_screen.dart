import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/history/history_tab.dart';
import 'package:ecosnap/features/home/dashboard_tab.dart';
import 'package:ecosnap/features/notifications/notifications_screen.dart';
import 'package:ecosnap/features/notifications/push_service.dart';
import 'package:ecosnap/features/profile/profile_tab.dart';
import 'package:ecosnap/features/rewards/rewards_tab.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _titles = ['EcoSnap', 'Rewards', 'History', 'Profile'];
  int _index = 0;
  int _reload = 0; // changing this makes the tabs reload their data
  int _unread = 0;
  StreamSubscription<RemoteMessage>? _pushSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshAll();
    });
    if (PushService.supported) {
      _pushSub = PushService.instance.foreground.listen(_onPush);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshAll();
  }

  void _bump() {
    setState(() {
      _reload++;
    });
  }

  Future<void> _loadUnread() async {
    try {
      final data = await context.read<AuthProvider>().api.get('/me/notifications?limit=1');
      if (mounted) {
        setState(() {
          _unread = (data['unreadCount'] as num).toInt();
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    await context.read<AuthProvider>().refreshUser();
    if (!mounted) return;
    await _loadUnread();
    if (mounted) _bump();
  }

  void _onPush(RemoteMessage m) {
    final n = m.notification;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(n == null ? 'New notification' : '${n.title ?? ''}: ${n.body ?? ''}'),
        action: SnackBarAction(label: 'View', onPressed: _openNotifications),
      ),
    );
    _refreshAll();
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    if (mounted) _loadUnread();
  }

  Future<void> _scan() async {
    final auth = context.read<AuthProvider>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubmitScreen()));
    await auth.refreshUser();
    if (mounted) _bump();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text('$_unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          DashboardTab(
            reloadToken: _reload,
            onSeeAll: () => setState(() {
              _index = 2;
            }),
          ),
          RewardsTab(reloadToken: _reload, onRedeemed: _bump),
          HistoryTab(reloadToken: _reload),
          const ProfileTab(),
        ],
      ),
      floatingActionButton: (_index == 0 || _index == 2)
          ? FloatingActionButton.extended(
              onPressed: _scan,
              icon: const Icon(Icons.photo_camera),
              label: const Text('Scan waste'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.card_giftcard), label: 'Rewards'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}