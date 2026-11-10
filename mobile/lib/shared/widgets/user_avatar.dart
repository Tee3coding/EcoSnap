import 'package:flutter/material.dart';

const _palette = [Color(0xFF3A7CA5), Color(0xFF2E8B57), Color(0xFF5B8C5A), Color(0xFFC0703A), Color(0xFFB5506C), Color(0xFF7B5EA7)];

// A round profile picture, or the first letter of the name on a colour taken from the name
class UserAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;
  const UserAvatar({super.key, required this.url, required this.name, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final color = _palette[name.codeUnits.fold<int>(0, (a, b) => a + b) % _palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      foregroundImage: url == null ? null : NetworkImage(url!),
      onForegroundImageError: url == null ? null : (_, _) {},
      child: Text(initial, style: TextStyle(fontSize: radius * 0.85, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}
