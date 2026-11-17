import 'dart:math';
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
    'branch_manager': ('Branch manager', 'Branch manager', 'Only the bookings and details of one drop-off branch'),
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

  Future<void> _setPassword(Map<String, dynamic> a) async {
    final password = await showDialog<String>(context: context, builder: (_) => _PasswordDialog(name: '${a['name']}'));
    if (password == null || !mounted) return;
    await _run(() => _api.patch('/admin/admins/${a['id']}', {'password': password}));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed. Give the new password to the branch manager.')));
  }

  Future<void> _toggle(Map<String, dynamic> a) =>
      _run(() => _api.patch('/admin/admins/${a['id']}', {'isActive': a['isActive'] != true}));

  Widget _row(Map<String, dynamic> a, int me) {
    final c = context.colors;
    final active = a['isActive'] == true;
    final isMe = a['id'] == me;
    final level = '${a['adminRole']}';
    final branch = level == 'branch_manager';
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
                  Text(branch ? '${a['username']}' : '${a['email']}', style: TextStyle(color: c.muted)),
                  if (branch && a['branch'] != null)
                    Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip('${a['branch']['name']}', tone: Tone.warn, icon: Icons.place_outlined)),
                ],
              ),
            ),
            if (branch) ...[
              Text(_levels[level]?.$1 ?? level, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(width: 16),
              SoftButton('Set password', icon: Icons.key_outlined, onPressed: _busy ? null : () => _setPassword(a)),
              const SizedBox(width: 20),
              Tooltip(message: active ? 'Active' : 'Switched off', child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(a))),
            ]
            else if (isMe)
              Text(_levels[level]?.$1 ?? level, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))
            else ...[
              SizedBox(
                width: 270,
                child: DropdownButtonFormField<String>(
                  initialValue: level,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  items: [for (final e in _levels.entries) if (e.key != 'branch_manager') DropdownMenuItem(value: e.key, child: Text(e.value.$2))],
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
            const tones = {'super': Tone.success, 'reviewer': Tone.info, 'moderator': Tone.accent, 'branch_manager': Tone.warn};
            return EqualGrid(
              columns: box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 640 ? 2 : 1),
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
  final _username = TextEditingController();
  String _level = 'reviewer';
  int? _branch;
  List<Map<String, dynamic>> _branches = [];
  bool _show = false;
  bool _autoUser = true; // the username was suggested, not typed

  bool get _isBranch => _level == 'branch_manager';

  @override
  void initState() {
    super.initState();
    _loadBranches();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  // The branches a manager can be given (every drop-off location)
  Future<void> _loadBranches() async {
    try {
      final data = await context.read<AuthProvider>().api.get('/admin/locations');
      if (mounted) setState(() => _branches = (data['locations'] as List).cast<Map<String, dynamic>>());
    } on ApiException {
      // the list stays empty and the form says so
    }
  }

  // A short, easy username from the branch name: the first word and three digits, for example "suria482"
  String _suggestUsername(String branchName) {
    final word = RegExp(r'[a-zA-Z]+').firstMatch(branchName)?.group(0)?.toLowerCase() ?? 'branch';
    return '${word.length > 10 ? word.substring(0, 10) : word}${100 + Random().nextInt(900)}';
  }

  // Choosing a branch fills in the username and name if they are still empty (the password is always typed by the super administrator)
  void _pickBranch(int? id) {
    final name = _branches.where((b) => (b['id'] as num).toInt() == id).map((b) => '${b['name']}').firstOrNull;
    setState(() {
      _branch = id;
      if (name == null) return;
      if (_autoUser || _username.text.trim().isEmpty) {
        _username.text = _suggestUsername(name);
        _autoUser = true;
      }
      if (_name.text.trim().isEmpty) _name.text = '$name branch';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminDialog(
      title: 'Add administrator',
      subtitle: 'They can sign in to this site with these details',
      confirmLabel: _isBranch ? 'Create branch manager' : 'Create',
      onConfirm: () {
        if (!_formKey.currentState!.validate()) return;
        Navigator.pop(context, {
          'name': _name.text.trim(),
          'password': _password.text,
          'adminRole': _level,
          if (_isBranch) ...{'username': _username.text.trim(), 'branchLocationId': _branch} else 'email': _email.text.trim(),
        });
      },
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField(
              'Level',
              child: DropdownButtonFormField<String>(
                initialValue: _level,
                icon: const Icon(Icons.keyboard_arrow_down),
                items: [for (final e in _AdminAccountsPageState._levels.entries) DropdownMenuItem(value: e.key, child: Text(e.value.$1))],
                onChanged: (v) => setState(() => _level = v!),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField('Name', child: TextFormField(controller: _name, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null)),
            const SizedBox(height: 14),
            if (_isBranch) ...[
              LabeledField(
                'Branch',
                child: DropdownButtonFormField<int>(
                  initialValue: _branch,
                  icon: const Icon(Icons.keyboard_arrow_down),
                  hint: Text(_branches.isEmpty ? 'Add a drop-off location first' : 'Choose a branch'),
                  items: [for (final b in _branches) DropdownMenuItem(value: (b['id'] as num).toInt(), child: Text('${b['name']}', overflow: TextOverflow.ellipsis))],
                  onChanged: _pickBranch,
                  validator: (v) => v == null ? 'Choose a branch' : null,
                ),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text('This manager sees only the bookings and details of this branch.', style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
              const SizedBox(height: 14),
              LabeledField(
                'Username',
                child: TextFormField(
                  controller: _username,
                  autocorrect: false,
                  onChanged: (_) => _autoUser = false,
                  decoration: InputDecoration(
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Suggest a new username',
                      onPressed: () {
                        final name = _branches.where((b) => (b['id'] as num).toInt() == _branch).map((b) => '${b['name']}').firstOrNull;
                        setState(() {
                          _username.text = _suggestUsername(name ?? 'branch');
                          _autoUser = true;
                        });
                      },
                    ),
                  ),
                  validator: (v) => RegExp(r'^[a-zA-Z0-9._-]{3,30}$').hasMatch((v ?? '').trim()) ? null : '3 to 30 letters, numbers, dots, dashes or underscores',
                ),
              ),
            ] else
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
              child: TextFormField(
                controller: _password,
                obscureText: !_show,
                validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null,
                decoration: InputDecoration(
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined), tooltip: _show ? 'Hide' : 'Show', onPressed: () => setState(() => _show = !_show)),
                    ],
                  ),
                ),
              ),
            ),
            if (_isBranch)
              Container(
                margin: const EdgeInsets.only(top: 16),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: context.colors.infoSoft, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: context.colors.info, size: 22),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('Branch managers sign in on the website only. Give them the username and password yourself; they cannot register or use the phone app.', style: TextStyle(height: 1.4, fontSize: 13.5))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Sets a new password for a branch manager (the old one is never shown)
class _PasswordDialog extends StatefulWidget {
  final String name;
  const _PasswordDialog({required this.name});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _show = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AdminDialog(
      title: 'Set password',
      subtitle: widget.name,
      confirmLabel: 'Change password',
      onConfirm: () {
        if (_formKey.currentState!.validate()) Navigator.pop(context, _password.text);
      },
      child: Form(
        key: _formKey,
        child: LabeledField(
          'New password (min 8 characters)',
          child: TextFormField(
            controller: _password,
            obscureText: !_show,
            validator: (v) => (v == null || v.length < 8) ? 'At least 8 characters' : null,
            decoration: InputDecoration(suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _show = !_show))),
          ),
        ),
      ),
    );
  }
}
