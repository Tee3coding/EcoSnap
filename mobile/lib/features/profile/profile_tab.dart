import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/appearance_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/blocked_users_screen.dart';
import 'package:ecosnap/features/community/leaderboard_screen.dart';
import 'package:ecosnap/features/community/profile_view.dart';
import 'package:ecosnap/features/guide/recycling_guide_screen.dart';
import 'package:ecosnap/features/notifications/notification_settings_screen.dart';

// The resident's own profile (picture, followers, posts) plus account details and log out
class ProfileTab extends StatelessWidget {
  final int reloadToken;
  const ProfileTab({super.key, required this.reloadToken});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    return ProfileView(
      userId: user.id,
      own: true,
      reloadToken: reloadToken,
      extra: [
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.stars_outlined),
                title: const Text('Points'),
                trailing: Text('${user.pointsBalance}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: const Text('Recycling guide'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const RecyclingGuideScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.emoji_events_outlined),
                title: const Text('Leaderboard'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const LeaderboardScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined),
                title: const Text('Notification settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen())),
              ),
              ListTile(
                leading: const Icon(Icons.block_outlined),
                title: const Text('Blocked people'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const BlockedUsersScreen())),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const AppearanceCard(),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: auth.logout,
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ],
    );
  }
}
