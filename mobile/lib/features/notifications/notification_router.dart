import 'package:flutter/material.dart';
import 'package:ecosnap/features/community/post_detail_screen.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

final homeTabRequest = ValueNotifier<int?>(null);

final homeScanRequest = ValueNotifier<int>(0);

const _tabs = {'home': 0, 'community': 1, 'rewards': 2, 'profile': 3};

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
