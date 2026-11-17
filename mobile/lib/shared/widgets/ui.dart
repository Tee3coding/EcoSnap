import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

// Small building blocks that give every screen the same look (see design/png/system).

enum Tone { success, warn, danger, info, neutral, accent }

// (soft background, strong foreground) for a tone, in the current light or dark theme
(Color, Color) toneColors(BuildContext context, Tone tone) {
  final c = context.colors;
  switch (tone) {
    case Tone.success:
      return (c.successSoft, c.success);
    case Tone.warn:
      return (c.warnSoft, c.warn);
    case Tone.danger:
      return (c.dangerSoft, c.danger);
    case Tone.info:
      return (c.infoSoft, c.info);
    case Tone.accent:
      return (c.accentSoft, c.accentDark);
    case Tone.neutral:
      return (c.surfaceAlt, c.muted);
  }
}

// Status pill: replaces coloured words such as "Approved" or "Waiting"
class StatusChip extends StatelessWidget {
  final String label;
  final Tone tone;
  final IconData? icon;
  const StatusChip(this.label, {super.key, this.tone = Tone.neutral, this.icon});

  // Picks a tone for the status words used in the app
  factory StatusChip.status(String status, {Key? key}) {
    switch (status) {
      case 'approved':
      case 'issued':
      case 'active':
      case 'visible':
      case 'resolved':
        return StatusChip(_label(status), key: key, tone: Tone.success, icon: Icons.check);
      case 'pending_review':
      case 'waiting':
      case 'open':
        return StatusChip(_label(status), key: key, tone: Tone.warn, icon: Icons.schedule);
      case 'rejected':
      case 'suspended':
      case 'expired':
        return StatusChip(_label(status), key: key, tone: Tone.danger, icon: Icons.close);
      case 'hidden':
      case 'used':
      case 'dismissed':
        return StatusChip(_label(status), key: key, tone: Tone.neutral);
      default:
        return StatusChip(_label(status), key: key);
    }
  }

  static String _label(String s) {
    switch (s) {
      case 'pending_review':
        return 'Waiting';
      case 'issued':
        return 'Active';
      default:
        return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: 4)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}

// Rounded square with an icon in a soft colour (leading element of list rows)
class IconTile extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final double size;
  const IconTile(this.icon, {super.key, this.tone = Tone.neutral, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: fg, size: size * 0.5),
    );
  }
}

// The one big green card per screen that shows the key number
class HeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(22)});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(colors: [c.heroStart, c.heroEnd], begin: Alignment.topLeft, end: Alignment.bottomRight),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(right: -30, top: -30, child: _bubble(150, 0.08)),
          Positioned(right: 40, bottom: -50, child: _bubble(120, 0.07)),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }

  Widget _bubble(double size, double alpha) =>
      Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)));
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

// Friendly empty state with an optional next step
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({super.key, this.icon = Icons.eco_outlined, required this.title, this.hint, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: c.successSoft, shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: c.success),
            ),
            const SizedBox(height: 20),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(hint!, textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

// Error with a retry button
class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorState(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(color: c.dangerSoft, shape: BoxShape.circle),
              child: Icon(Icons.error_outline, size: 44, color: c.danger),
            ),
            const SizedBox(height: 20),
            Text('Something went wrong', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: TextStyle(color: c.muted)),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Try again')),
            ],
          ],
        ),
      ),
    );
  }
}

// A light band that sweeps from left to right over its child (used on the loading skeletons)
class Shimmer extends StatefulWidget {
  final Widget child;
  const Shimmer({super.key, required this.child});

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = context.isDark ? Colors.white.withValues(alpha: 0.10) : Colors.white.withValues(alpha: 0.95);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) => LinearGradient(
          colors: [Colors.transparent, glow, Colors.transparent],
          stops: const [0.35, 0.5, 0.65],
          transform: _SlideGradient(_c.value),
        ).createShader(rect),
        child: child,
      ),
    );
  }
}

// Moves a gradient from fully left of the box to fully right of it
class _SlideGradient extends GradientTransform {
  final double t; // 0 to 1
  const _SlideGradient(this.t);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * (t * 2 - 1) * 1.4, 0, 0);
}

// Grey placeholder rows shown while a list loads (instead of a bare spinner)
class SkeletonList extends StatelessWidget {
  final int rows;
  final double rowHeight;
  const SkeletonList({super.key, this.rows = 4, this.rowHeight = 72});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Shimmer(child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        for (var i = 0; i < rows; i++)
          Container(
            height: rowHeight,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: context.scheme.surface, borderRadius: BorderRadius.circular(20)),
            child: Row(
              children: [
                Container(width: 44, height: 44, decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(14))),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: 12, width: 150 - i * 12.0, decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(6))),
                      const SizedBox(height: 8),
                      Container(height: 10, width: 90, decoration: BoxDecoration(color: c.line.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(5))),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    ));
  }
}

// A card row: leading tile, title, subtitle, trailing value or chevron
class AppRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const AppRow({super.key, this.leading, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12.5, color: c.muted)),
                  ],
                ),
              ),
              if (trailing != null) trailing! else if (onTap != null) Icon(Icons.chevron_right, color: c.faint),
            ],
          ),
        ),
      ),
    );
  }
}

// Asks a yes/no question in a centred dialog (icon, title, text, Cancel and a confirm button).
// The confirm button is red when [danger] is true. Returns true if confirmed.
Future<bool> confirmSheet(BuildContext context, {required String title, String? message, required String confirmLabel, bool danger = false, IconData? icon}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[IconTile(icon, tone: danger ? Tone.danger : Tone.success, size: 52), const SizedBox(height: 16)],
            Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            if (message != null) ...[const SizedBox(height: 8), Text(message, style: TextStyle(color: ctx.colors.muted, height: 1.4))],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: ctx.colors.surfaceAlt, foregroundColor: ctx.scheme.onSurface),
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: danger ? FilledButton.styleFrom(backgroundColor: ctx.colors.danger, foregroundColor: Colors.white) : null,
                    onPressed: () => Navigator.pop(ctx, true),
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return ok == true;
}
