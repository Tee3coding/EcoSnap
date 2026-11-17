import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/blocked_users_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/community/profile_view.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/notifications/notification_settings_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// The resident's own profile (picture, followers, posts) plus shortcuts, appearance and log out
class ProfileTab extends StatelessWidget {
  final int reloadToken;
  const ProfileTab({super.key, required this.reloadToken});

  Widget _menu(BuildContext context, List<(IconData, String, Tone, Widget Function())> rows) {
    final c = context.colors;
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => rows[i].$4())),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    IconTile(rows[i].$1, tone: rows[i].$3, size: 40),
                    const SizedBox(width: 14),
                    Expanded(child: Text(rows[i].$2, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                    Icon(Icons.chevron_right, color: c.faint),
                  ],
                ),
              ),
            ),
            if (i < rows.length - 1) Divider(indent: 70, endIndent: 16, color: c.line),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();
    final c = context.colors;

    return ProfileView(
      userId: user.id,
      own: true,
      reloadToken: reloadToken,
      // points sit next to the Edit profile button
      headerExtra: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(99)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.star_rounded, size: 18, color: c.accentDark),
            const SizedBox(width: 6),
            Text(formatNumber(user.pointsBalance), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.accentDark)),
          ],
        ),
      ),
      menu: Column(
        children: [
          _menu(context, [
            (Icons.history, 'Recent activity', Tone.neutral, () => const HistoryScreen()),
            (Icons.menu_book_outlined, 'Recycling guide', Tone.info, () => const RecyclingGuideScreen()),
            (Icons.place_outlined, 'Drop-off points', Tone.success, () => const DropoffScreen()),
            (Icons.emoji_events_outlined, 'Leaderboard', Tone.accent, () => const LeaderboardScreen()),
            (Icons.notifications_active_outlined, 'Notification settings', Tone.success, () => const NotificationSettingsScreen()),
            (Icons.block_outlined, 'Blocked people', Tone.danger, () => const BlockedUsersScreen()),
          ]),
        ],
      ),
    );
  }
}
