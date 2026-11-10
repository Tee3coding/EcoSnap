import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/admin/widgets/grid_rows.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Super administrators manage other administrators here: add, change level, switch off
class AdminAccountsPage extends StatefulWidget {
  const AdminAccountsPage({super.key});

  @override
  State<AdminAccountsPage> createState() => _AdminAccountsPageState();
}

class _AdminAccountsPageState extends State<AdminAccountsPage> {
  // key: (full name, short chip label, what it may do)
  static const _levels = {
    'super': ('Super administrator', 'Super', 'Everything, including managing administrators'),
    'reviewer': ('Reviewer', 'Reviewer', 'Photo reviews, rewards and vouchers, analytics, exports'),
    'moderator': ('Moderator', 'Moderator', 'Residents, community moderation and reports'),
  };

  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;
  Future<Map<String, dynamic>> _load() => _api.get('/admin/admins');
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

  Future<void> _add() async {
    final data = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const _NewAdminDialog());
    if (data == null || !mounted) return;
    await _run(() => _api.post('/admin/admins', data));
  }

  Future<void> _changeLevel(Map<String, dynamic> a, String level) =>
      _run(() => _api.patch('/admin/admins/${a['id']}', {'adminRole': level}));

  Future<void> _toggle(Map<String, dynamic> a) =>
      _run(() => _api.patch('/admin/admins/${a['id']}', {'isActive': a['isActive'] != true}));

  Widget _row(Map<String, dynamic> a, int me) {
    final c = context.colors;
    final active = a['isActive'] == true;
    final isMe = a['id'] == me;
    final level = '${a['adminRole']}';
    return Opacity(
      opacity: active || isMe ? 1 : 0.7,
      child: AdminCard(
        padding: const EdgeInsets.fromLTRB(26, 18, 26, 18),
        child: Row(
          children: [
            LetterAvatar(name: '${a['name']}', radius: 28),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${a['name']}${isMe ? ' (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                  Text('${a['email']}', style: TextStyle(color: c.muted)),
                ],
              ),
            ),
            if (isMe)
              Text(_levels[level]?.$1 ?? level, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))
            else ...[
              SizedBox(
                width: 270,
                child: DropdownButtonFormField<String>(
                  initialValue: level,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  items: [for (final e in _levels.entries) DropdownMenuItem(value: e.key, child: Text(e.value.$2))],
                  onChanged: _busy ? null : (v) => v == level ? null : _changeLevel(a, v!),
                ),
              ),
              const SizedBox(width: 20),
              Tooltip(
                message: active ? 'Active' : 'Switched off',
                child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(a)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().user!.id;
    return AdminPage(
      actions: [AdminActionButton('Add administrator', icon: Icons.add, filled: true, onPressed: _busy ? null : _add)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          LayoutBuilder(builder: (context, box) {
            const tones = {'super': Tone.success, 'reviewer': Tone.info, 'moderator': Tone.accent};
            return EqualGrid(
              columns: box.maxWidth >= 720 ? 3 : 1,
              children: [
                for (final e in _levels.entries)
                  AdminCard(
                    padding: const EdgeInsets.fromLTRB(26, 22, 26, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(alignment: Alignment.centerLeft, child: StatusChip(e.value.$2, tone: tones[e.key] ?? Tone.neutral)),
                        const SizedBox(height: 10),
                        Text(e.value.$3, style: TextStyle(color: context.colors.muted)),
                      ],
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(height: 20),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final admins = (snap.data!['admins'] as List).cast<Map<String, dynamic>>();
              return Column(
                children: [for (final a in admins) Padding(padding: const EdgeInsets.only(bottom: 14), child: _row(a, me))],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _NewAdminDialog extends StatefulWidget {
  const _NewAdminDialog();

  @override
  State<_NewAdminDialog> createState() => _NewAdminDialogState();
}

class _NewAdminDialogState extends State<_NewAdminDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _level = 'reviewer';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminDialog(
      title: 'Add administrator',
      subtitle: 'They can sign in to this site with these details',
      confirmLabel: 'Create',
      onConfirm: () {
        if (!_formKey.currentState!.validate()) return;
        Navigator.pop(context, {
          'name': _name.text.trim(),
          'email': _email.text.trim(),
          'password': _password.text,
          'adminRole': _level,
        });
      },
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField('Name', child: TextFormField(controller: _name, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null)),
            const SizedBox(height: 14),
            LabeledField(
              'Email',
              child: TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Password (min 8 characters)',
              child: TextFormField(controller: _password, obscureText: true, validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Level',
              child: DropdownButtonFormField<String>(
                initialValue: _level,
                icon: const Icon(Icons.keyboard_arrow_down),
                items: [for (final e in _AdminAccountsPageState._levels.entries) DropdownMenuItem(value: e.key, child: Text(e.value.$1))],
                onChanged: (v) => setState(() => _level = v!),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
