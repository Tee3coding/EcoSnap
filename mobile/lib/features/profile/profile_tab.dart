import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/profile_view.dart';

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
                leading: const Icon(Icons.email_outlined),
                title: const Text('Email'),
                trailing: Text(user.email),
              ),
              ListTile(
                leading: const Icon(Icons.stars_outlined),
                title: const Text('Points'),
                trailing: Text('${user.pointsBalance}'),
              ),
            ],
          ),
        ),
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
