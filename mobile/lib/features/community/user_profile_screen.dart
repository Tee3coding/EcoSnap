import 'package:flutter/material.dart';
import 'package:ecosnap/features/community/profile_view.dart';

// Another resident's profile, opened from a post, a notification, or a follower list
class UserProfileScreen extends StatelessWidget {
  final int userId;
  const UserProfileScreen({super.key, required this.userId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ProfileView(userId: userId),
    );
  }
}
