import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/profile_view.dart';
import 'package:ecosnap/features/community/report_actions.dart';

// Another resident's profile, opened from a post, a notification, or a follower list
class UserProfileScreen extends StatelessWidget {
  final int userId;
  const UserProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthProvider>();
    final isMe = auth.user?.id == userId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (!isMe)
            PopupMenuButton<String>(
              onSelected: (v) async {
                final navigator = Navigator.of(context);
                if (v == 'report') {
                  await reportContent(context, auth.api, type: 'user', id: userId);
                } else if (v == 'block') {
                  final blocked = await blockUser(context, auth.api, userId: userId, name: 'this person');
                  if (blocked) navigator.pop();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'report', child: Text('Report this person')),
                PopupMenuItem(value: 'block', child: Text('Block this person')),
              ],
            ),
        ],
      ),
      body: ProfileView(userId: userId),
    );
  }
}
