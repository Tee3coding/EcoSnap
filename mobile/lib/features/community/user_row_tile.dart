import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/community/follow_button.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// One person in a list: picture, name, a grey line under it, and a follow button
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
    final followers = (user['followersCount'] as num?)?.toInt();

    String? subtitle;
    if (followsYou && !isFollowing) {
      subtitle = 'Follows you';
    } else if (followers != null) {
      subtitle = '$followers followers';
    } else if (bio.isNotEmpty) {
      subtitle = bio;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Row(
            children: [
              UserAvatar(url: user['avatarUrl'] as String?, name: name, radius: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isMe ? '$name (you)' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    if (subtitle != null) Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, color: context.colors.muted)),
                  ],
                ),
              ),
              if (!isMe)
                FollowButton(userId: (user['id'] as num).toInt(), name: name, isFollowing: isFollowing, followsYou: followsYou),
            ],
          ),
        ),
      ),
    );
  }
}
