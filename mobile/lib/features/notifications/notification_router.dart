import 'package:flutter/material.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';

// One place that decides what a notification opens, used by the in-app list and by push taps.
final navigatorKey = GlobalKey<NavigatorState>();

// Tabs of the resident app; HomeScreen listens to this and switches tab.
final homeTabRequest = ValueNotifier<int?>(null);

const _tabs = {'home': 0, 'community': 1, 'rewards': 2, 'history': 3, 'profile': 4};

// [target] is the notification's related type: post, user, vouchers, or a tab name.
Future<void> openNotificationTarget(String? target, int? id) async {
  final nav = navigatorKey.currentState;
  if (nav == null || target == null) return;

  if (target == 'post' && id != null) {
    await nav.push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: id)));
  } else if (target == 'user' && id != null) {
    await nav.push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id)));
  } else if (target == 'vouchers') {
    await nav.push(MaterialPageRoute(builder: (_) => const VouchersScreen()));
  } else if (_tabs.containsKey(target)) {
    nav.popUntil((route) => route.isFirst);
    homeTabRequest.value = _tabs[target];
  }
}
