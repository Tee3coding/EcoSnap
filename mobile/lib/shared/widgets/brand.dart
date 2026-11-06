import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

// The EcoSnap mark: a leaf on a green gradient tile
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 72});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(colors: [c.heroStart, c.heroEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.eco, color: Colors.white, size: size * 0.55),
          Positioned(right: size * 0.2, top: size * 0.2, child: Container(width: size * 0.12, height: size * 0.12, decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle))),
        ],
      ),
    );
  }
}

// Logo, title and one line of text at the top of the login, register and reset screens
class BrandHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  const BrandHeader({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const BrandMark(),
        const SizedBox(height: 22),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: context.colors.muted, fontSize: 14.5)),
        const SizedBox(height: 28),
      ],
    );
  }
}
