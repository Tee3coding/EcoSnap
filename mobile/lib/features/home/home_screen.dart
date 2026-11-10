import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart' show RemoteMessage;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/community_tab.dart';
import 'package:ecosnap/features/community/create_post_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/community/post_search_screen.dart';
import 'package:ecosnap/features/community/user_search_screen.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';
import 'package:ecosnap/core/theme/appearance_widgets.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/home/dashboard_tab.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/notifications/notifications_screen.dart';
import 'package:ecosnap/features/notifications/push_service.dart';
import 'package:ecosnap/features/profile/profile_tab.dart';
import 'package:ecosnap/features/rewards/rewards_tab.dart';
import 'package:ecosnap/features/submission/presentation/submit_screen.dart';
import 'package:ecosnap/shared/widgets/app_bottom_bar.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  // Tabs: 0 Home, 1 Community, 2 Rewards, 3 Profile. Scan is the button in the middle of the bar.
  static const _titles = ['EcoSnap', 'Community', 'Rewards', 'Profile'];
  static const _home = 0;
  static const _community = 1;
  static const _rewards = 2;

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
        persist: false, // a snackbar with an action stays until dismissed unless this is false
        duration: const Duration(seconds: 5),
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

  void _openHistory() {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
  }

  Widget _bell() {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: _openNotifications,
      style: IconButton.styleFrom(backgroundColor: context.scheme.surface, minimumSize: const Size(46, 46)),
      icon: Badge(
        isLabelVisible: _unread > 0,
        label: Text(_unread > 9 ? '9+' : '$_unread'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }

  // Round buttons at the right of each tab's title (Community: search; Rewards: vouchers; Profile: appearance)
  List<Widget> _tabActions() {
    final style = IconButton.styleFrom(backgroundColor: context.scheme.surface, minimumSize: const Size(46, 46));
    switch (_index) {
      case _community:
        return [
          IconButton(
            tooltip: 'Search posts and #hashtags',
            style: style,
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PostSearchScreen())),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Find people',
            style: style,
            icon: const Icon(Icons.people_outline),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UserSearchScreen()));
              if (mounted) _bump();
            },
          ),
        ];
      case _rewards:
        return [
          IconButton(
            tooltip: 'My vouchers',
            style: style,
            icon: const Icon(Icons.sell_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VouchersScreen())),
          ),
        ];
      case 3:
        return [
          IconButton(
            tooltip: 'Appearance',
            style: style,
            icon: const Icon(Icons.tune),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 16), child: AppearanceCard())),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Log out',
            style: style,
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ];
      default:
        return [_bell()];
    }
  }

  Widget _headerActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Leaderboard',
          style: IconButton.styleFrom(backgroundColor: context.scheme.surface, minimumSize: const Size(46, 46)),
          icon: const Icon(Icons.emoji_events_outlined),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
        ),
        const SizedBox(width: 8),
        _bell(),
      ],
    );
  }

  Widget? _fab() {
    if (_index == _community) {
      return FloatingActionButton.extended(
        onPressed: _newPost,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('New post'),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Home draws its own greeting row; the other tabs get a normal app bar
      appBar: _index == _home
          ? null
          : AppBar(
              title: Text(_titles[_index], style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
              toolbarHeight: 64,
              actions: [..._tabActions(), const SizedBox(width: 12)],
            ),
      body: IndexedStack(
        index: _index,
        children: [
          DashboardTab(
            reloadToken: _reload,
            onSeeAll: _openHistory,
            onScan: _scan,
            onRewards: () => setState(() => _index = _rewards),
            headerActions: _headerActions(),
          ),
          CommunityTab(reloadToken: _reload),
          RewardsTab(reloadToken: _reload, onRedeemed: _bump),
          ProfileTab(reloadToken: _reload),
        ],
      ),
      floatingActionButton: _fab(),
      bottomNavigationBar: AppBottomBar(
        selected: _index,
        onTab: (i) => setState(() => _index = i),
        onScan: _scan,
      ),
    );
  }
}
