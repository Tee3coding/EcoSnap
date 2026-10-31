import 'package:flutter/material.dart';

// A round profile picture, or the first letter of the name when there is no picture
class UserAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;
  const UserAvatar({super.key, required this.url, required this.name, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name[0].toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundImage: url == null ? null : NetworkImage(url!),
      onBackgroundImageError: url == null ? null : (_, __) {},
      child: url == null ? Text(initial, style: TextStyle(fontSize: radius * 0.8)) : null,
    );
  }
}
