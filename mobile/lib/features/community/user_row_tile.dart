import 'package:flutter/material.dart';
import 'package:ecosnap/features/community/follow_button.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// One person in a list: picture, name, and a follow button
class UserRowTile extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onTap;
  const UserRowTile({super.key, required this.user, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final name = user['name'] as String;
    final isMe = user['isMe'] == true;
    final isFollowing = user['isFollowing'] == true;
    final followsYou = user['followsYou'] == true;
    final bio = (user['bio'] as String?) ?? '';

    String? subtitle;
    if (followsYou && !isFollowing) {
      subtitle = 'Follows you';
    } else if (bio.isNotEmpty) {
      subtitle = bio;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: UserAvatar(url: user['avatarUrl'] as String?, name: name),
      title: Text(isMe ? '$name (you)' : name),
      subtitle: subtitle == null ? null : Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: isMe
          ? null
          : FollowButton(
              userId: (user['id'] as num).toInt(),
              name: name,
              isFollowing: isFollowing,
              followsYou: followsYou,
            ),
      onTap: onTap,
    ));
  }
}
