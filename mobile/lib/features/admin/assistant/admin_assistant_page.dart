import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/assistant/faq_form_dialog.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/admin/widgets/grid_rows.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Admin: the recycling assistant. FAQ answers it uses (also shown when Gemini is busy), and the thumbs and
// comments residents left in the last 24 hours (feedback is deleted after one day).
class AdminAssistantPage extends StatefulWidget {
  const AdminAssistantPage({super.key});

  @override
  State<AdminAssistantPage> createState() => _AdminAssistantPageState();
}

class _AdminAssistantPageState extends State<AdminAssistantPage> {
  late Future<Map<String, dynamic>> _future;
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;
  Future<Map<String, dynamic>> _load() => _api.get('/admin/assistant');
  void _reload() => setState(() {
        _future = _load();
      });

  Future<void> _run(Future<void> Function() action, String ok) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(ok)));
      if (mounted) _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add() async {
    final data = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const FaqFormDialog());
    if (data == null || !mounted) return;
    await _run(() => _api.post('/admin/assistant/faq', data), 'FAQ added.');
  }

  Future<void> _edit(Map<String, dynamic> f) async {
    final data = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => FaqFormDialog(faq: f));
    if (data == null || !mounted) return;
    if (data['delete'] == true) {
      final ok = await askConfirm(context, title: 'Delete this FAQ?', subtitle: '${f['question']}', message: 'The assistant will no longer use it. This cannot be undone.', confirmLabel: 'Delete', danger: true);
      if (!ok || !mounted) return;
      await _run(() => _api.delete('/admin/assistant/faq/${f['id']}'), 'FAQ deleted.');
      return;
    }
    await _run(() => _api.patch('/admin/assistant/faq/${f['id']}', data), 'FAQ updated.');
  }

  Future<void> _toggle(Map<String, dynamic> f) =>
      _run(() => _api.patch('/admin/assistant/faq/${f['id']}', {'isActive': f['isActive'] != true}), f['isActive'] == true ? 'FAQ hidden from the assistant.' : 'FAQ is visible to the assistant again.');

  Widget _stat(IconData icon, String label, int value, Tone tone) {
    final c = context.colors;
    final (bg, fg) = toneColors(context, tone);
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(
        children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: fg, size: 24)),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 13.5))),
          Text('$value', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _comments(List<Map<String, dynamic>> comments) {
    final c = context.colors;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: Text('Comments from the last 24 hours', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
              Text('Deleted automatically after one day', style: TextStyle(fontSize: 12.5, color: c.muted)),
            ],
          ),
          const SizedBox(height: 12),
          if (comments.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('No comments in the last 24 hours.', style: TextStyle(color: c.muted)))
          else
            for (final m in comments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Container(width: 36, height: 36, decoration: BoxDecoration(color: c.dangerSoft, borderRadius: BorderRadius.circular(12)), child: Icon(Icons.thumb_down_outlined, size: 18, color: c.danger)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${m['comment']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          Text(timeAgo(m['createdAt'] as String?), style: TextStyle(fontSize: 12, color: c.muted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      searchHint: 'Search FAQ',
      actions: [AdminActionButton('Add FAQ', icon: Icons.add, filled: true, onPressed: _busy ? null : _add)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final data = snap.data!;
              final stats = (data['stats'] as Map).cast<String, dynamic>();
              final all = (data['faqs'] as List).cast<Map<String, dynamic>>();
              final comments = (data['comments'] as List).cast<Map<String, dynamic>>();
              final items = [
                for (final f in all)
                  if (_query.isEmpty || '${f['question']} ${f['answer']} ${(f['keywords'] as List).join(' ')}'.toLowerCase().contains(_query)) f,
              ];
              int n(String k) => (stats[k] as num?)?.toInt() ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(builder: (context, box) {
                    return EqualGrid(
                      columns: box.maxWidth >= 800 ? 3 : 1,
                      children: [
                        _stat(Icons.chat_bubble_outline, 'Questions today', n('questionsToday'), Tone.info),
                        _stat(Icons.thumb_up_outlined, 'Helpful (last 24 h)', n('helpful'), Tone.success),
                        _stat(Icons.thumb_down_outlined, 'Not helpful (last 24 h)', n('notHelpful'), Tone.danger),
                      ],
                    );
                  }),
                  const SizedBox(height: 18),
                  if (all.isEmpty)
                    const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.menu_book_outlined, title: 'No FAQ answers yet', hint: 'Tap "Add FAQ" to teach the assistant an answer of your own.'))
                  else if (items.isEmpty)
                    const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.search_off, title: 'Nothing matches'))
                  else
                    AdminTable(
                      headers: const ['QUESTION', 'KEYWORDS', 'UPDATED', 'VISIBLE'],
                      flex: const [5, 4, 2, 1],
                      minWidth: 860,
                      onTap: [for (final f in items) _busy ? null : () => _edit(f)],
                      rows: [
                        for (final f in items)
                          [
                            Text('${f['question']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Wrap(spacing: 6, runSpacing: 4, children: [for (final k in (f['keywords'] as List).cast<String>()) StatusChip(k, tone: Tone.neutral)]),
                            Text(timeAgo(f['updatedAt'] as String?), style: TextStyle(color: c.muted, fontSize: 14.5)),
                            Switch(value: f['isActive'] == true, onChanged: _busy ? null : (_) => _toggle(f)),
                          ],
                      ],
                    ),
                  const SizedBox(height: 18),
                  _comments(comments),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
