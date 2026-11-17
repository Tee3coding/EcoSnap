import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/motivation/announcement_card.dart';
import 'package:ecosnap/features/admin/motivation/tips_card.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Lets an admin edit the motivational lines added to notifications and the daily reminder.
class AdminMotivationPage extends StatefulWidget {
  const AdminMotivationPage({super.key});

  @override
  State<AdminMotivationPage> createState() => _AdminMotivationPageState();
}

const _kinds = {
  'points_earned': ('Points approved', 'Added when a submission is approved'),
  'review_result': ('Submission rejected', 'Added when a submission is rejected'),
  'redemption': ('Reward redeemed', 'Added when a resident redeems a reward'),
  'daily': ('Daily reminder', 'The body of the daily reminder (sent to residents who have not scanned today)'),
};

class _AdminMotivationPageState extends State<AdminMotivationPage> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/motivation');

  void _reload() => setState(() { _future = _load(); });

  Future<void> _manage(String kind) async {
    await showDialog<void>(context: context, builder: (_) => _KindDialog(kind: kind, api: _api));
    if (mounted) _reload();
  }

  Widget _pair(Widget a, Widget b) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 900) return Column(children: [a, const SizedBox(height: 20), b]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 20), Expanded(child: b)]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          _pair(const AnnouncementCard(), const TipsCard()),
          const SizedBox(height: 20),
          AdminCard(
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Motivational messages', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('One active line is picked at random for each notification type.', style: TextStyle(color: c.muted, fontSize: 13.5)),
                const SizedBox(height: 20),
                FutureBuilder<Map<String, dynamic>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
                    }
                    if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
                    final all = (snap.data!['messages'] as List).cast<Map<String, dynamic>>();
                    return LayoutBuilder(builder: (context, box) {
                      final cols = box.maxWidth >= 700 ? 2 : 1;
                      const gap = 20.0;
                      final w = (box.maxWidth - gap * (cols - 1)) / cols;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          for (final entry in _kinds.entries)
                            SizedBox(
                              width: w,
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(24, 22, 20, 22),
                                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(22)),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(entry.value.$1, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                                          const SizedBox(height: 4),
                                          Text(() {
                                            final n = all.where((m) => m['kind'] == entry.key).length;
                                            return '$n ${n == 1 ? 'message' : 'messages'}';
                                          }(), style: TextStyle(color: c.muted)),
                                        ],
                                      ),
                                    ),
                                    SoftButton('Edit', tone: SoftTone.success, onPressed: () => _manage(entry.key)),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Every message of one kind: edit, delete, switch on or off, add a new one
class _KindDialog extends StatefulWidget {
  final String kind;
  final ApiClient api;
  const _KindDialog({required this.kind, required this.api});

  @override
  State<_KindDialog> createState() => _KindDialogState();
}

class _KindDialogState extends State<_KindDialog> {
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = widget.api.get('/admin/motivation');
  }

  void _reload() => setState(() { _future = widget.api.get('/admin/motivation'); });

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (mounted) _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askText(String title, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AdminDialog(
        title: title,
        confirmLabel: 'Save',
        onConfirm: () {
          final text = controller.text.trim();
          if (text.length >= 3) Navigator.pop(ctx, text);
        },
        child: TextField(controller: controller, autofocus: true, maxLines: 3, maxLength: 255, decoration: const InputDecoration(counterText: '')),
      ),
    );
  }

  Future<void> _add() async {
    final text = await _askText('New message');
    if (text == null || !mounted) return;
    await _run(() => widget.api.post('/admin/motivation', {'kind': widget.kind, 'message': text}));
  }

  Future<void> _edit(Map<String, dynamic> m) async {
    final text = await _askText('Edit message', initial: '${m['message']}');
    if (text == null || !mounted) return;
    await _run(() => widget.api.patch('/admin/motivation/${m['id']}', {'message': text}));
  }

  Future<void> _delete(Map<String, dynamic> m) async {
    final ok = await askConfirm(context, title: 'Delete message?', message: '${m['message']}', confirmLabel: 'Delete', danger: true);
    if (!ok || !mounted) return;
    await _run(() => widget.api.delete('/admin/motivation/${m['id']}'));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final info = _kinds[widget.kind]!;
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 30, 32, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(info.$1, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                  SoftButton('Add', tone: SoftTone.success, icon: Icons.add, onPressed: _busy ? null : _add),
                ],
              ),
              const SizedBox(height: 4),
              Text(info.$2, style: TextStyle(color: c.muted)),
              const SizedBox(height: 14),
              Flexible(
                child: FutureBuilder<Map<String, dynamic>>(
                  future: _future,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
                    }
                    if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
                    final mine = (snap.data!['messages'] as List).cast<Map<String, dynamic>>().where((m) => m['kind'] == widget.kind).toList();
                    if (mine.isEmpty) return Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('No messages yet. Tap Add.', style: TextStyle(color: c.muted)));
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        for (final m in mine) ...[
                          Divider(color: c.line),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(child: Text('${m['message']}', style: TextStyle(fontSize: 15, color: m['isActive'] == true ? null : c.faint))),
                                IconButton(icon: const Icon(Icons.edit_outlined, size: 21), tooltip: 'Edit', onPressed: _busy ? null : () => _edit(m)),
                                IconButton(icon: const Icon(Icons.delete_outline, size: 21), tooltip: 'Delete', onPressed: _busy ? null : () => _delete(m)),
                                Tooltip(
                                  message: m['isActive'] == true ? 'In use' : 'Switched off',
                                  child: Switch(
                                    value: m['isActive'] == true,
                                    onChanged: _busy ? null : (v) => _run(() => widget.api.patch('/admin/motivation/${m['id']}', {'isActive': v})),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Align(alignment: Alignment.centerRight, child: SoftButton('Done', onPressed: () => Navigator.pop(context))),
            ],
          ),
        ),
      ),
    );
  }
}
