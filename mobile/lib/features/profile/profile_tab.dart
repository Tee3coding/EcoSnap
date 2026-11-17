import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/chat_settings.dart';
import 'package:ecosnap/features/community/blocked_users_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/community/profile_view.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/locations/dropoff_screen.dart';
import 'package:ecosnap/features/history/history_screen.dart';
import 'package:ecosnap/features/notifications/notification_settings_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// One line of the Profile menu: opens a screen (page), or does something else (onTap) with an optional switch (trailing)
class _MenuRow {
  final IconData icon;
  final String label;
  final Tone tone;
  final String? subtitle;
  final Widget Function()? page;
  final VoidCallback? onTap;
  final Widget? trailing;
  const _MenuRow(this.icon, this.label, this.tone, {this.subtitle, this.page, this.onTap, this.trailing});
}

// The resident's own profile (picture, followers, posts) plus shortcuts, appearance and log out
class ProfileTab extends StatelessWidget {
  final int reloadToken;
  const ProfileTab({super.key, required this.reloadToken});

  Widget _menu(BuildContext context, List<_MenuRow> rows) {
    final c = context.colors;
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            InkWell(
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              onTap: rows[i].onTap ?? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => rows[i].page!())),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    IconTile(rows[i].icon, tone: rows[i].tone, size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rows[i].label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          if (rows[i].subtitle != null) Text(rows[i].subtitle!, style: TextStyle(fontSize: 12.5, color: c.muted)),
                        ],
                      ),
                    ),
                    rows[i].trailing ?? Icon(Icons.chevron_right, color: c.faint),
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
            _MenuRow(Icons.history, 'Recent activity', Tone.neutral, page: () => const HistoryScreen()),
            _MenuRow(Icons.menu_book_outlined, 'Recycling guide', Tone.info, page: () => const RecyclingGuideScreen()),
            _MenuRow(Icons.place_outlined, 'Drop-off points', Tone.success, page: () => const DropoffScreen()),
            _MenuRow(Icons.emoji_events_outlined, 'Leaderboard', Tone.accent, page: () => const LeaderboardScreen()),
            // the floating assistant button: on or off for this account
            _MenuRow(
              Icons.eco_outlined,
              'Recycling assistant',
              Tone.success,
              subtitle: 'Show the chat button',
              onTap: () => ChatSettings.setEnabled(user.id, !ChatSettings.enabled.value),
              trailing: ValueListenableBuilder<bool>(
                valueListenable: ChatSettings.enabled,
                builder: (_, on, __) => Switch(value: on, onChanged: (v) => ChatSettings.setEnabled(user.id, v)),
              ),
            ),
            _MenuRow(Icons.notifications_active_outlined, 'Notification settings', Tone.success, page: () => const NotificationSettingsScreen()),
            _MenuRow(Icons.block_outlined, 'Blocked people', Tone.danger, page: () => const BlockedUsersScreen()),
          ]),
        ],
      ),
    );
  }
}
