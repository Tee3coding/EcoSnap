import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// A branch manager's own location: it can change the opening hours, what it accepts and the note.
// The place itself (name and map position) stays with the super administrator.
class AdminMyBranchPage extends StatefulWidget {
  const AdminMyBranchPage({super.key});

  @override
  State<AdminMyBranchPage> createState() => _AdminMyBranchPageState();
}

class _AdminMyBranchPageState extends State<AdminMyBranchPage> {
  static const _types = ['plastic', 'paper', 'glass', 'metal', 'ewaste', 'organic'];

  late Future<Map<String, dynamic>> _future;
  final _hours = TextEditingController();
  final _note = TextEditingController();
  final Set<String> _accepts = {};
  bool _filled = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _hours.dispose();
    _note.dispose();
    super.dispose();
  }

  ApiClient get _api => context.read<AuthProvider>().api;
  Future<Map<String, dynamic>> _load() => _api.get('/admin/my-branch');

  void _fill(Map<String, dynamic> l) {
    if (_filled) return;
    _filled = true;
    _hours.text = (l['hours'] as String?) ?? '';
    _note.text = (l['note'] as String?) ?? '';
    _accepts
      ..clear()
      ..addAll(((l['accepts'] as List?) ?? const []).cast<String>());
  }

  Future<void> _save() async {
    if (_accepts.isEmpty) {
      setState(() => _error = 'Choose at least one item type');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.patch('/admin/my-branch', {
        'hours': _hours.text.trim().isEmpty ? null : _hours.text.trim(),
        'accepts': _types.where(_accepts.contains).toList(),
        'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      });
      messenger.showSnackBar(const SnackBar(content: Text('Branch details saved.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    return AdminPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: () => setState(() { _future = _load(); }));
              final l = (snap.data!['location'] as Map).cast<String, dynamic>();
              _fill(l);
              return Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: AdminCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const IconTile(Icons.place_outlined, tone: Tone.success, size: 52),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${l['name']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                                  Text('${l['address']}', style: TextStyle(color: c.muted, fontSize: 13.5)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        LabeledField('Opening hours', child: TextField(controller: _hours)),
                        Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text('Write the times as 10:00 - 22:00. Residents can only book times inside them.', style: TextStyle(fontSize: 12.5, color: c.muted))),
                        const SizedBox(height: 20),
                        Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('Accepts', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted))),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final t in _types)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _accepts.contains(t) ? _accepts.remove(t) : _accepts.add(t);
                                  _error = null;
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                                  decoration: BoxDecoration(color: _accepts.contains(t) ? s.primaryContainer : c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                                  child: Text(prettyCategory(t), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: _accepts.contains(t) ? s.primary : c.muted)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        LabeledField('Note (optional)', child: TextField(controller: _note, maxLength: 255, decoration: const InputDecoration(counterText: ''))),
                        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
                        const SizedBox(height: 22),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(200, 52)),
                          onPressed: _saving ? null : _save,
                          child: _saving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save changes'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
