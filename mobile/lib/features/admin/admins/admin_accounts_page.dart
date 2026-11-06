import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// Super administrators manage other administrators here: add, change level, switch off
class AdminAccountsPage extends StatefulWidget {
  const AdminAccountsPage({super.key});

  @override
  State<AdminAccountsPage> createState() => _AdminAccountsPageState();
}

class _AdminAccountsPageState extends State<AdminAccountsPage> {
  static const _levels = {
    'super': ('Super administrator', 'Everything, including managing administrators'),
    'reviewer': ('Reviewer', 'Photo reviews, rewards and vouchers, analytics, exports'),
    'moderator': ('Moderator', 'Residents, community moderation and reports'),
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

  @override
  Widget build(BuildContext context) {
    final me = context.watch<AuthProvider>().user!.id;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            const SizedBox.shrink(),
            const Spacer(),
            FilledButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add administrator'),
            ),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(builder: (context, box) {
          const tones = {'super': Tone.success, 'reviewer': Tone.info, 'moderator': Tone.accent};
          final cols = box.maxWidth >= 720 ? 3 : 1;
          final w = (box.maxWidth - 16 * (cols - 1)) / cols;
          return Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              for (final e in _levels.entries)
                SizedBox(
                  width: w,
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusChip(e.value.$1, tone: tones[e.key] ?? Tone.neutral),
                          const SizedBox(height: 8),
                          Text(e.value.$2, style: TextStyle(fontSize: 12.5, color: context.colors.muted)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        }),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
            final admins = (snap.data!['admins'] as List).cast<Map<String, dynamic>>();
            return Column(
              children: [
                for (final a in admins)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      leading: UserAvatar(url: null, name: '${a['name']}', radius: 22),
                      title: Text('${a['name']}${a['id'] == me ? '  (you)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${a['email']}\nLast login: ${formatDate(a['lastLoginAt'] as String?)}'),
                      isThreeLine: true,
                      trailing: a['id'] == me
                          ? StatusChip(_levels[a['adminRole']]?.$1 ?? '${a['adminRole']}', tone: Tone.success)
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DropdownButton<String>(
                                  value: a['adminRole'] as String,
                                  items: [
                                    for (final e in _levels.entries)
                                      DropdownMenuItem(value: e.key, child: Text(e.value.$1)),
                                  ],
                                  onChanged: _busy ? null : (v) => v == a['adminRole'] ? null : _changeLevel(a, v!),
                                ),
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: a['isActive'] == true ? 'Active' : 'Switched off',
                                  child: Switch(value: a['isActive'] == true, onChanged: _busy ? null : (_) => _toggle(a)),
                                ),
                              ],
                            ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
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
    return AlertDialog(
      title: const Text('Add administrator'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Password (min 8 characters)'),
                  validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _level,
                  decoration: const InputDecoration(labelText: 'Level'),
                  items: const [
                    DropdownMenuItem(value: 'super', child: Text('Super administrator')),
                    DropdownMenuItem(value: 'reviewer', child: Text('Reviewer')),
                    DropdownMenuItem(value: 'moderator', child: Text('Moderator')),
                  ],
                  onChanged: (v) => setState(() => _level = v!),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'name': _name.text.trim(),
              'email': _email.text.trim(),
              'password': _password.text,
              'adminRole': _level,
            });
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
