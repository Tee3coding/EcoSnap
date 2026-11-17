import 'package:flutter/material.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';

// One place that decides what a notification opens, used by the in-app list and by push taps.
final navigatorKey = GlobalKey<NavigatorState>();

// Tabs of the resident app; HomeScreen listens to this and switches tab.
final homeTabRequest = ValueNotifier<int?>(null);

// Asks the home screen to open the camera screen (used by the assistant's "Scan a photo" button).
final homeScanRequest = ValueNotifier<int>(0);

// Home tab 0, Community 1, Rewards 2, Profile 3. History is its own screen (it is not a tab any more).
const _tabs = {'home': 0, 'community': 1, 'rewards': 2, 'profile': 3};

// [target] is the notification's related type: post, user, vouchers, or a tab name.
Future<void> openNotificationTarget(String? target, int? id) async {
  final nav = navigatorKey.currentState;
  if (nav == null || target == null) return;

  if (target == 'post' && id != null) {
    await nav.push(MaterialPageRoute(builder: (_) => PostDetailScreen(postId: id)));
  } else if (target == 'user' && id != null) {
    await nav.push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id)));
  } else if (target == 'history') {
    await nav.push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
  } else if (target == 'vouchers') {
    await nav.push(MaterialPageRoute(builder: (_) => const VouchersScreen()));
  } else if (_tabs.containsKey(target)) {
    nav.popUntil((route) => route.isFirst);
    homeTabRequest.value = _tabs[target];
  }
}
