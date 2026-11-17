import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/theme_provider.dart';

// One round button that switches between light and dark at once. The sun and moon turn and fade into each other.
// Used in the admin top bar and the resident Profile top bar.
class ThemeToggleButton extends StatelessWidget {
  final bool filled; // true = white (or dark surface) circle behind the icon
  const ThemeToggleButton({super.key, this.filled = true});

  @override
  Widget build(BuildContext context) {
    final theme = context.read<ThemeProvider>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: dark ? 'Switch to light mode' : 'Switch to dark mode',
      style: filled ? IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, minimumSize: const Size(46, 46)) : null,
      onPressed: () => theme.set(dark ? ThemeMode.light : ThemeMode.dark),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        switchInCurve: Curves.easeOutBack,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween<double>(begin: 0.75, end: 1).animate(animation),
          child: ScaleTransition(scale: animation, child: FadeTransition(opacity: animation, child: child)),
        ),
        child: Icon(dark ? Icons.dark_mode : Icons.light_mode_outlined, key: ValueKey(dark)),
      ),
    );
  }
}
