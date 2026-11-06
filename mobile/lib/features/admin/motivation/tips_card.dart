import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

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
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(tip == null ? 'New tip' : 'Edit tip'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: text,
                  autofocus: true,
                  maxLength: 500,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('General tip')),
                    for (final c in _categories) DropdownMenuItem<String?>(value: c, child: Text(prettyCategory(c))),
                  ],
                  onChanged: (v) => setLocal(() => category = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final t = text.text.trim();
                if (t.length >= 5) Navigator.pop(ctx, {'text': t, 'category': category});
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;

    final body = {'text': result['text'], 'category': result['category']};
    await _run(() => tip == null ? _api.post('/admin/tips', body) : _api.patch('/admin/tips/${tip['id']}', body));
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            final header = ListTile(
              title: Text('Recycling tips', style: Theme.of(context).textTheme.titleMedium),
              subtitle: const Text('Shown in the residents\' recycling guide and sometimes in the daily reminder'),
              trailing: TextButton.icon(
                onPressed: _busy ? null : () => _edit(),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
            );
            if (snap.connectionState != ConnectionState.done) {
              return Column(children: [header, const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())]);
            }
            if (snap.hasError) {
              return Column(children: [header, Text('${snap.error}'), TextButton(onPressed: _reload, child: const Text('Retry'))]);
            }
            final tips = (snap.data!['tips'] as List).cast<Map<String, dynamic>>();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header,
                for (final t in tips)
                  ListTile(
                    title: Text('${t['text']}', style: TextStyle(color: t['isActive'] == true ? null : context.colors.muted)),
                    subtitle: Text(t['category'] == null ? 'General' : prettyCategory(t['category'] as String?)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit_outlined), tooltip: 'Edit', onPressed: _busy ? null : () => _edit(tip: t)),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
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
            );
          },
        ),
      ),
    );
  }
}
