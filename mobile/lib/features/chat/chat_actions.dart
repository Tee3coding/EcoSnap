import 'package:flutter/material.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';

// The buttons an answer can offer, and what each one opens. The server only ever sends these names.
const chatActionLabels = {
  'dropoff': ('Open Drop-off points', Icons.place_outlined),
  'rewards': ('Open Rewards', Icons.card_giftcard_outlined),
  'vouchers': ('Open My vouchers', Icons.sell_outlined),
  'history': ('Open Recent activity', Icons.history),
  'guide': ('Open Recycling guide', Icons.menu_book_outlined),
  'scan': ('Scan a photo', Icons.photo_camera_outlined),
};

// Opens the screen for an action. A tab or the camera is reached by going back to the home screen first.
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
