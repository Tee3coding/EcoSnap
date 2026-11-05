import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/users/adjust_points_dialog.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

// An administrator's view of one account: details, points, warnings, and the actions
// Adjust points, Send warning, and Suspend / Reactivate
class UserDetailScreen extends StatefulWidget {
  final int userId;
  const UserDetailScreen({super.key, required this.userId});

  @override
  State<UserDetailScreen> createState() => _UserDetailScreenState();
}

class _UserDetailScreenState extends State<UserDetailScreen> {
  Map<String, dynamic>? _user;
  List<Map<String, dynamic>> _tx = [];
  List<Map<String, dynamic>> _warnings = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.get('/admin/users/${widget.userId}');
      if (!mounted) return;
      setState(() {
        _user = data['user'] as Map<String, dynamic>;
        _tx = (data['transactions'] as List).cast<Map<String, dynamic>>();
        _warnings = ((data['warnings'] as List?) ?? []).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _fail(ApiException e) async {
    if (e.status == 401) {
      await context.read<AuthProvider>().logout();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _adjust() async {
    final u = _user!;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => AdjustPointsDialog(
        name: u['name'] as String,
        balance: (u['pointsBalance'] as num).toInt(),
      ),
    );
    if (data == null || !mounted) return;

    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _api.post('/admin/users/${widget.userId}/points', data);
      messenger.showSnackBar(SnackBar(
          content: Text('Done. New balance: ${res['result']['newBalance']} points.')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _warn() async {
    final u = _user!;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Send a warning to ${u['name']}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 255,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'What did they do wrong?',
            helperText: 'The resident receives this as a notification',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Send warning')),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    if (reason.length < 3) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Please write a reason (at least 3 characters).')));
      return;
    }

    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _api.post('/admin/users/${widget.userId}/warn', {'reason': reason});
      messenger.showSnackBar(SnackBar(
          content: Text('Warning sent. This resident now has ${res['result']['warningCount']} warning(s).')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _toggleActive() async {
    final u = _user!;
    final active = u['isActive'] == true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(active ? 'Suspend account' : 'Reactivate account'),
        content: Text(active
            ? 'Suspend ${u['name']}? They will be signed out and cannot log in until reactivated.'
            : 'Reactivate ${u['name']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(active ? 'Suspend' : 'Reactivate')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.patch('/admin/users/${widget.userId}/status', {'isActive': !active});
      messenger.showSnackBar(SnackBar(
          content: Text(active ? 'Account suspended.' : 'Account reactivated.')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 120, child: Text(label, style: const TextStyle(color: Colors.grey))),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_user == null ? 'User' : '${_user!['name']}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _user == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error ?? 'Could not load this user'),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _content(),
    );
  }

  Widget _content() {
    final u = _user!;
    final isResident = u['role'] == 'user';
    final active = u['isActive'] == true;
    final warningCount = (u['warningCount'] as num?)?.toInt() ?? 0;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(child: UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}', radius: 48)),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row('Email', '${u['email']}'),
                    _row('Role', isResident ? 'Resident' : 'Administrator'),
                    _row('Status', active ? 'Active' : 'Suspended'),
                    _row('Warnings', '$warningCount'),
                    _row('Points', '${u['pointsBalance']}'),
                    _row('Submissions', '${u['submissions']} (${u['approved']} approved)'),
                    _row('Joined', formatDate(u['createdAt'] as String?)),
                    _row('Last login', formatDate(u['lastLoginAt'] as String?)),
                  ],
                ),
              ),
            ),
            if (isResident) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _warn,
                      style: FilledButton.styleFrom(backgroundColor: Colors.orange),
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: const Text('Send warning'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _toggleActive,
                      style: OutlinedButton.styleFrom(foregroundColor: active ? Colors.red : Colors.green),
                      icon: Icon(active ? Icons.block : Icons.check_circle_outline),
                      label: Text(active ? 'Suspend' : 'Reactivate'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _adjust,
                  icon: const Icon(Icons.stars),
                  label: const Text('Adjust points'),
                ),
              ),
            ],
            if (_warnings.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Warnings', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final w in _warnings)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                    title: Text('${w['reason']}'),
                    subtitle: Text('${formatDate(w['createdAt'] as String?)} - by ${w['adminName'] ?? 'an administrator'}'),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Text('Recent point activity', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (_tx.isEmpty)
              const Card(
                child: Padding(padding: EdgeInsets.all(16), child: Text('No point activity yet')),
              )
            else
              for (final t in _tx)
                Card(
                  child: ListTile(
                    leading: Icon(
                      (t['amount'] as num) >= 0 ? Icons.add_circle : Icons.remove_circle,
                      color: (t['amount'] as num) >= 0 ? Colors.green : Colors.red,
                    ),
                    title: Text('${t['type']}'),
                    subtitle: Text(
                        '${t['note'] ?? ''}\n${formatDate(t['createdAt'] as String?)}  -  Balance ${t['balanceAfter']}'),
                    isThreeLine: true,
                    trailing: Text(
                      '${(t['amount'] as num) >= 0 ? '+' : ''}${t['amount']}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: (t['amount'] as num) >= 0 ? Colors.green : Colors.red,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
