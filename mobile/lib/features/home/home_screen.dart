import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/community_tab.dart';
import 'package:ecosnap/features/community/create_post_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/history/history_tab.dart';
import 'package:ecosnap/features/home/dashboard_tab.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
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
  static const _titles = ['EcoSnap', 'Community', 'Rewards', 'History', 'Profile'];
  static const _home = 0;
  static const _community = 1;
  static const _history = 3;

  int _index = 0;
  int _reload = 0; // changing this makes the tabs reload their data
  int _unread = 0;
  StreamSubscription<RemoteMessage>? _pushSub;
  StreamSubscription<RemoteMessage>? _openedSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshAll();
    });
    if (PushService.supported) {
      _pushSub = PushService.instance.foreground.listen(_onPush);
      _openedSub = PushService.instance.opened.listen(_onPushTapped);
    }
    homeTabRequest.addListener(_onTabRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A push tap that started the app
      final pending = PushService.instance.pendingOpen;
      PushService.instance.pendingOpen = null;
      if (pending != null) _onPushTapped(pending);
    });
  }

  void _onTabRequest() {
    final tab = homeTabRequest.value;
    if (tab == null) return;
    homeTabRequest.value = null;
    if (mounted) setState(() => _index = tab);
  }

  void _onPushTapped(RemoteMessage m) {
    final id = int.tryParse('${m.data['relatedId'] ?? ''}');
    openNotificationTarget(m.data['relatedType'] as String?, id);
    _loadUnread();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pushSub?.cancel();
    _openedSub?.cancel();
    homeTabRequest.removeListener(_onTabRequest);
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
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    if (mounted) {
      _loadUnread();
      _bump();
    }
  }

  Future<void> _scan() async {
    final auth = context.read<AuthProvider>();
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SubmitScreen()));
    await auth.refreshUser();
    if (mounted) _bump();
  }

  Future<void> _newPost() async {
    final posted = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const CreatePostScreen()));
    if (posted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Post shared.')));
      _bump();
    }
  }

  Widget? _fab() {
    if (_index == _home || _index == _history) {
      return FloatingActionButton.extended(
        onPressed: _scan,
        icon: const Icon(Icons.photo_camera),
        label: const Text('Scan waste'),
      );
    }
    if (_index == _community) {
      return FloatingActionButton.extended(
        onPressed: _newPost,
        icon: const Icon(Icons.edit),
        label: const Text('New post'),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          IconButton(
            tooltip: 'Leaderboard',
            icon: const Icon(Icons.emoji_events_outlined),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Badge(
              isLabelVisible: _unread > 0,
              label: Text(_unread > 9 ? '9+' : '$_unread'),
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
              _index = _history;
            }),
          ),
          CommunityTab(reloadToken: _reload),
          RewardsTab(reloadToken: _reload, onRedeemed: _bump),
          HistoryTab(reloadToken: _reload),
          ProfileTab(reloadToken: _reload),
        ],
      ),
      floatingActionButton: _fab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() {
          _index = i;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'Community'),
          NavigationDestination(icon: Icon(Icons.card_giftcard), label: 'Rewards'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
