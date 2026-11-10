import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Building blocks shared by every admin page, matching design/png/admin:
// page header with actions in the top bar, pill tabs, tables, tonal buttons, letter avatars, dialogs.

// ---------------------------------------------------------------- top bar plumbing

// What the page asks the top bar to show
class AdminHeader {
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final ValueChanged<String>? onSearch;
  final String searchHint;
  final VoidCallback? onBack;
  final Object owner;
  const AdminHeader({
    required this.owner,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.onSearch,
    this.searchHint = 'Search',
    this.onBack,
  });
}

// Lets a page reach the shell's top bar
class AdminChrome extends InheritedWidget {
  final ValueNotifier<AdminHeader?> header;
  final void Function(String tabTitle) goTo; // switch to a sidebar tab by its name
  const AdminChrome({super.key, required this.header, required this.goTo, required super.child});

  static void open(BuildContext context, String tabTitle) =>
      context.dependOnInheritedWidgetOfExactType<AdminChrome>()?.goTo(tabTitle);

  static ValueNotifier<AdminHeader?>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminChrome>()?.header;

  @override
  bool updateShouldNotify(AdminChrome old) => header != old.header;
}

// Wrap a page in this to put its title and buttons in the top bar
class AdminPage extends StatefulWidget {
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final ValueChanged<String>? onSearch;
  final String searchHint;
  final Widget child;
  const AdminPage({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.onSearch,
    this.searchHint = 'Search',
    required this.child,
  });

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  ValueNotifier<AdminHeader?>? _header;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _header = AdminChrome.maybeOf(context);
  }

  void _publish() {
    final h = _header;
    if (h == null) return;
    final nav = Navigator.of(context);
    final canPop = nav.canPop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      h.value = AdminHeader(
        owner: this,
        title: widget.title,
        subtitle: widget.subtitle,
        actions: widget.actions,
        onSearch: widget.onSearch,
        searchHint: widget.searchHint,
        onBack: canPop ? () => nav.maybePop() : null,
      );
    });
  }

  @override
  void dispose() {
    final h = _header;
    if (h != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (h.value?.owner == this) h.value = null;
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _publish();
    return widget.child;
  }
}

// A button for the top bar: green fill (main action) or pale green (secondary)
class AdminActionButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filled;
  const AdminActionButton(this.label, {super.key, this.icon, this.onPressed, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final s = context.scheme;
    final style = (filled
        ? FilledButton.styleFrom(backgroundColor: s.primary, foregroundColor: s.onPrimary)
        : FilledButton.styleFrom(backgroundColor: s.primaryContainer, foregroundColor: s.primary))
        .copyWith(minimumSize: const WidgetStatePropertyAll(Size(64, 52)), padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 26)));
    final text = Text(label, style: const TextStyle(fontWeight: FontWeight.w700));
    return icon == null
        ? FilledButton(style: style, onPressed: onPressed, child: text)
        : FilledButton.icon(style: style, onPressed: onPressed, icon: Icon(icon, size: 20), label: text);
  }
}

// The round search field in the top bar
class HeaderSearch extends StatefulWidget {
  final ValueChanged<String> onChanged;
  final String hint;
  const HeaderSearch({super.key, required this.onChanged, this.hint = 'Search'});

  @override
  State<HeaderSearch> createState() => _HeaderSearchState();
}

class _HeaderSearchState extends State<HeaderSearch> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: 300,
      height: 52,
      child: TextField(
        controller: _c,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          hintText: widget.hint,
          filled: true,
          fillColor: c.surfaceAlt,
          prefixIcon: Icon(Icons.search, color: c.muted),
          contentPadding: EdgeInsets.zero,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.scheme.primary, width: 1.5)),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- tabs, cards, avatars

// "Waiting (7) | Approved | Rejected": the selected one is a white pill
class PillTabs<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  const PillTabs({super.key, required this.items, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label) in items)
            GestureDetector(
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 600 ? 14 : 28, vertical: 13),
                decoration: BoxDecoration(
                  color: v == value ? s.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: v == value ? [BoxShadow(color: s.shadow.withValues(alpha: 0.10), blurRadius: 8, offset: const Offset(0, 2))] : null,
                ),
                child: Text(label,
                    style: TextStyle(fontWeight: v == value ? FontWeight.w800 : FontWeight.w500, color: v == value ? s.primary : c.muted, fontSize: 14.5)),
              ),
            ),
        ],
      ),
    );
  }
}

// White rounded panel
class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  const AdminCard({super.key, required this.child, this.padding = const EdgeInsets.all(22), this.color});

  @override
  Widget build(BuildContext context) {
    return Card(margin: EdgeInsets.zero, color: color, child: Padding(padding: padding, child: child));
  }
}

const _avatarColors = [Color(0xFF3A7CA5), Color(0xFF2E8B57), Color(0xFF5B8C5A), Color(0xFFC0703A), Color(0xFFB5506C), Color(0xFF7B5EA7)];

// Round picture, or the first letter on a colour taken from the name
class LetterAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double radius;
  const LetterAvatar({super.key, required this.name, this.url, this.radius = 22});

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final color = _avatarColors[name.codeUnits.fold<int>(0, (a, b) => a + b) % _avatarColors.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      foregroundImage: url == null ? null : NetworkImage(url!),
      onForegroundImageError: url == null ? null : (_, __) {},
      child: Text(letter, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: radius * 0.85)),
    );
  }
}

// Avatar + bold name + grey email, used in tables
class NameCell extends StatelessWidget {
  final String name;
  final String? email;
  final String? avatarUrl;
  const NameCell({super.key, required this.name, this.email, this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        LetterAvatar(name: name, url: avatarUrl),
        const SizedBox(width: 14),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              if (email != null) Text(email!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.colors.muted, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}

// A table in a card: small grey header, then rows split by hairlines
class AdminTable extends StatelessWidget {
  final List<String> headers;
  final List<int> flex;
  final List<List<Widget>> rows;
  final List<VoidCallback?>? onTap;
  final List<Color?>? rowColors;
  final double minWidth;
  const AdminTable({super.key, required this.headers, required this.flex, required this.rows, this.onTap, this.rowColors, this.minWidth = 760});

  Widget _line(List<Widget> cells, {EdgeInsets padding = const EdgeInsets.symmetric(vertical: 12)}) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(flex: flex[i], child: Align(alignment: Alignment.centerLeft, child: cells[i])),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final table = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _line([
          for (final h in headers)
            Text(h, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: c.faint)),
        ], padding: const EdgeInsets.fromLTRB(0, 8, 0, 14)),
        for (var i = 0; i < rows.length; i++) ...[
          Divider(height: 1, color: c.line),
          InkWell(
            onTap: onTap?[i],
            child: Container(color: rowColors?[i], child: _line(rows[i])),
          ),
        ],
      ],
    );
    return AdminCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: LayoutBuilder(builder: (context, box) {
        if (box.maxWidth >= minWidth) return table;
        return SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: minWidth, child: table));
      }),
    );
  }
}

// ---------------------------------------------------------------- buttons

enum SoftTone { neutral, danger, success }

// Pill button in a soft tint: grey, red or green (Delete, Hide, Unhide, Comments...)
class SoftButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final SoftTone tone;
  final IconData? icon;
  final bool expand;
  const SoftButton(this.label, {super.key, this.onPressed, this.tone = SoftTone.neutral, this.icon, this.expand = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    final (bg, fg) = switch (tone) {
      SoftTone.neutral => (c.surfaceAlt, s.onSurface),
      SoftTone.danger => (c.dangerSoft, c.danger),
      SoftTone.success => (c.successSoft, s.primary),
    };
    final disabled = onPressed == null;
    return Material(
      color: disabled ? bg.withValues(alpha: 0.5) : bg,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
              Text(label, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 14.5)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- dialogs

// Small label above a field, as in the mockups
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const LabeledField(this.label, {super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.colors.muted))),
        child,
      ],
    );
  }
}

// The one dialog pattern: big title, grey subtitle, content, Cancel + main button
class AdminDialog extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final String cancelLabel;
  final String confirmLabel;
  final bool danger;
  final bool busy;
  final VoidCallback? onConfirm;
  final double width;
  const AdminDialog({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.cancelLabel = 'Cancel',
    required this.confirmLabel,
    this.danger = false,
    this.busy = false,
    this.onConfirm,
    this.width = 520,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(32, 30, 32, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!, style: TextStyle(color: c.muted))],
              const SizedBox(height: 20),
              child,
              const SizedBox(height: 28),
              Row(
                children: [
                  const Spacer(),
                  Expanded(flex: 2, child: SoftButton(cancelLabel, expand: true, onPressed: busy ? null : () => Navigator.pop(context))),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: danger ? FilledButton.styleFrom(backgroundColor: c.danger, foregroundColor: Colors.white) : null,
                      onPressed: busy ? null : onConfirm,
                      child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)) : Text(confirmLabel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Reason prompt used by "Reject with a reason" and "Hide this post/comment"
Future<String?> askReason(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String confirmLabel,
  String hint = 'Reason (at least 3 characters)',
  List<String> quick = const [],
  bool danger = true,
}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final ok = controller.text.trim().length >= 3;
        return AdminDialog(
          title: title,
          subtitle: subtitle,
          confirmLabel: confirmLabel,
          danger: danger,
          onConfirm: ok ? () => Navigator.pop(ctx, controller.text.trim()) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                minLines: 4,
                maxLines: 4,
                maxLength: 255,
                onChanged: (_) => setLocal(() {}),
                decoration: InputDecoration(hintText: hint, counterText: '', alignLabelWithHint: true),
              ),
              if (quick.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final q in quick)
                      ActionChip(
                        label: Text(q, style: const TextStyle(fontSize: 13)),
                        onPressed: () => setLocal(() => controller.text = q),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

// A plain yes/no question in the same dialog style. Returns true when confirmed.
Future<bool> askConfirm(
  BuildContext context, {
  required String title,
  String? subtitle,
  String? message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AdminDialog(
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      danger: danger,
      onConfirm: () => Navigator.pop(ctx, true),
      child: message == null ? const SizedBox.shrink() : Text(message, style: TextStyle(color: ctx.colors.muted, height: 1.4)),
    ),
  );
  return ok == true;
}

// Status words as flat pills (no icon), the way the admin mockups show them
Widget adminChip(BuildContext context, String status) {
  final (label, tone) = switch (status) {
    'pending_review' || 'waiting' || 'open' => ('Waiting', Tone.warn),
    'approved' => ('Approved', Tone.success),
    'rejected' => ('Rejected', Tone.danger),
    'active' || 'issued' => ('Active', Tone.success),
    'suspended' => ('Suspended', Tone.danger),
    'visible' => ('Visible', Tone.success),
    'hidden' => ('Hidden', Tone.danger),
    'resolved' => ('Resolved', Tone.success),
    'dismissed' => ('Dismissed', Tone.neutral),
    'used' => ('Used', Tone.neutral),
    'expired' => ('Expired', Tone.danger),
    _ => (status.isEmpty ? status : status[0].toUpperCase() + status.substring(1), Tone.neutral),
  };
  return StatusChip(label, tone: tone);
}
