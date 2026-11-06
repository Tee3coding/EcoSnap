import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

// Bottom navigation with four tabs and a round Scan button in the middle that never changes.
class AppBottomBar extends StatelessWidget {
  final int selected; // 0 Home, 1 Community, 2 Rewards, 3 Profile
  final ValueChanged<int> onTab;
  final VoidCallback onScan;
  const AppBottomBar({super.key, required this.selected, required this.onTab, required this.onScan});

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.forum_outlined, Icons.forum_rounded, 'Community'),
    (Icons.card_giftcard_outlined, Icons.card_giftcard, 'Rewards'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  Widget _item(BuildContext context, int i) {
    final (icon, activeIcon, label) = _tabs[i];
    final on = selected == i;
    final s = context.scheme;
    final c = context.colors;
    return Expanded(
      child: InkWell(
        onTap: () => onTab(i),
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 56,
                height: 30,
                decoration: BoxDecoration(color: on ? s.primaryContainer : Colors.transparent, borderRadius: BorderRadius.circular(15)),
                child: Icon(on ? activeIcon : icon, size: 22, color: on ? s.primary : c.muted),
              ),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: on ? FontWeight.w800 : FontWeight.w500, color: on ? s.primary : c.muted)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.scheme;
    return Material(
      color: s.surface,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Row(
                children: [
                  _item(context, 0),
                  _item(context, 1),
                  const Expanded(child: SizedBox()), // room for the Scan button
                  _item(context, 2),
                  _item(context, 3),
                ],
              ),
              Positioned(
                top: -26,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: 'Scan waste',
                      child: GestureDetector(
                        onTap: onScan,
                        child: Container(
                          width: 62,
                          height: 62,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: s.primary,
                            border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 5),
                            boxShadow: [BoxShadow(color: s.primary.withValues(alpha: 0.4), blurRadius: 12, offset: const Offset(0, 5))],
                          ),
                          child: Icon(Icons.photo_camera_outlined, color: s.onPrimary, size: 28),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Scan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: s.primary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
