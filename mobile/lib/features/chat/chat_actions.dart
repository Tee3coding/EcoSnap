import 'package:flutter/material.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';

const chatActionLabels = {
  'dropoff': ('Open Drop-off points', Icons.place_outlined),
  'rewards': ('Open Rewards', Icons.card_giftcard_outlined),
  'vouchers': ('Open My vouchers', Icons.sell_outlined),
  'history': ('Open Recent activity', Icons.history),
  'guide': ('Open Recycling guide', Icons.menu_book_outlined),
  'scan': ('Scan a photo', Icons.photo_camera_outlined),
};

void openChatAction(String action) {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  switch (action) {
    case 'dropoff':
      nav.push(MaterialPageRoute(builder: (_) => const DropoffScreen()));
    case 'vouchers':
      nav.push(MaterialPageRoute(builder: (_) => const VouchersScreen()));
    case 'history':
      nav.push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
    case 'guide':
      nav.push(MaterialPageRoute(builder: (_) => const RecyclingGuideScreen()));
    case 'rewards':
      nav.popUntil((r) => r.isFirst);
      homeTabRequest.value = 2;
    case 'scan':
      nav.popUntil((r) => r.isFirst);
      homeScanRequest.value++;
  }
}
