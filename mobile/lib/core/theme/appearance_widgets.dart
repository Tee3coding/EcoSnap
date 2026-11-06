import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/theme_provider.dart';

// Card with a System / Light / Dark choice shown as small previews (resident Profile tab)
class AppearanceCard extends StatelessWidget {
  const AppearanceCard({super.key});

  Widget _tile(BuildContext context, ThemeProvider theme, ThemeMode mode, String label, Color bg, Color fg, Color accent) {
    final on = theme.mode == mode;
    final s = Theme.of(context).colorScheme;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => theme.set(mode),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? s.primary : Theme.of(context).dividerColor, width: on ? 2.5 : 1.5),
          ),
          child: Column(
            children: [
              Container(
                height: 54,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 12, decoration: BoxDecoration(color: fg, borderRadius: BorderRadius.circular(4))),
                    const SizedBox(height: 6),
                    Container(height: 6, width: 30, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(3))),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(label, style: TextStyle(fontWeight: on ? FontWeight.w800 : FontWeight.w600, color: on ? s.primary : null)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    const green = Color(0xFF1F7A4D);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text('Appearance', style: Theme.of(context).textTheme.titleMedium),
            ),
            Row(
              children: [
                _tile(context, theme, ThemeMode.light, 'Light', const Color(0xFFF4F7F3), Colors.white, green),
                _tile(context, theme, ThemeMode.dark, 'Dark', const Color(0xFF0F1A14), const Color(0xFF17251D), const Color(0xFF52C48A)),
                _tile(context, theme, ThemeMode.system, 'System', const Color(0xFFF4F7F3), const Color(0xFF17251D), green),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Small menu for the admin app bar
class ThemeMenuButton extends StatelessWidget {
  const ThemeMenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Appearance',
      icon: const Icon(Icons.brightness_6_outlined),
      initialValue: theme.mode,
      onSelected: theme.set,
      itemBuilder: (_) => const [
        PopupMenuItem(value: ThemeMode.system, child: Text('System')),
        PopupMenuItem(value: ThemeMode.light, child: Text('Light')),
        PopupMenuItem(value: ThemeMode.dark, child: Text('Dark')),
      ],
    );
  }
}
