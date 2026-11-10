import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Recycling tips: shown in the residents' recycling guide and sometimes in the daily reminder
class TipsCard extends StatefulWidget {
  const TipsCard({super.key});

  @override
  State<TipsCard> createState() => _TipsCardState();
}

class _TipsCardState extends State<TipsCard> {
  static const _categories = ['plastic', 'paper', 'glass', 'metal', 'organic', 'ewaste'];

  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/tips');

  void _reload() => setState(() => _future = _load());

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

  Future<void> _edit({Map<String, dynamic>? tip}) async {
    final text = TextEditingController(text: tip == null ? '' : '${tip['text']}');
    String? category = tip?['category'] as String?;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AdminDialog(
          title: tip == null ? 'New tip' : 'Edit tip',
          subtitle: 'Shown in the recycling guide',
          confirmLabel: 'Save',
          onConfirm: () {
            final t = text.text.trim();
            if (t.length >= 5) Navigator.pop(ctx, {'text': t, 'category': category});
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabeledField('Tip', child: TextField(controller: text, autofocus: true, maxLength: 500, minLines: 3, maxLines: 5, decoration: const InputDecoration(counterText: ''))),
              const SizedBox(height: 14),
              LabeledField(
                'Category',
                child: DropdownButtonFormField<String?>(
                  initialValue: category,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('General tip')),
                    for (final c in _categories) DropdownMenuItem<String?>(value: c, child: Text(prettyCategory(c))),
                  ],
                  onChanged: (v) => setLocal(() => category = v),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;

    final body = {'text': result['text'], 'category': result['category']};
    await _run(() => tip == null ? _api.post('/admin/tips', body) : _api.patch('/admin/tips/${tip['id']}', body));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 12),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          final header = Row(
            children: [
              const Expanded(child: Text('Recycling tips', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
              SoftButton('Add', tone: SoftTone.success, icon: Icons.add, onPressed: _busy ? null : () => _edit()),
            ],
          );
          if (snap.connectionState != ConnectionState.done) {
            return Column(children: [header, const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())]);
          }
          if (snap.hasError) {
            return Column(children: [header, const SizedBox(height: 12), ErrorState('${snap.error}', onRetry: _reload)]);
          }
          final tips = (snap.data!['tips'] as List).cast<Map<String, dynamic>>();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              header,
              const SizedBox(height: 10),
              for (final t in tips) ...[
                Divider(color: c.line),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${t['text']}', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: t['isActive'] == true ? null : c.faint)),
                            const SizedBox(height: 6),
                            StatusChip(t['category'] == null ? 'General' : prettyCategory(t['category'] as String?), tone: Tone.neutral),
                          ],
                        ),
                      ),
                      IconButton(icon: const Icon(Icons.edit_outlined, size: 21), tooltip: 'Edit', onPressed: _busy ? null : () => _edit(tip: t)),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 21),
                        tooltip: 'Delete',
                        onPressed: _busy ? null : () => _run(() => _api.delete('/admin/tips/${t['id']}')),
                      ),
                      Switch(
                        value: t['isActive'] == true,
                        onChanged: _busy ? null : (v) => _run(() => _api.patch('/admin/tips/${t['id']}', {'isActive': v})),
                      ),
                    ],
                  ),
                ),
              ],
              if (tips.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text('No tips yet', style: TextStyle(color: c.muted))),
            ],
          );
        },
      ),
    );
  }
}
