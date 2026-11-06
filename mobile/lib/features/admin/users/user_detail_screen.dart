import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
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

  Widget _row(String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(width: 110, child: Text(label, style: TextStyle(color: context.colors.muted))),
            Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
          ],
        ),
      );

  Widget _text(String v) => Text(v, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_user == null ? 'User' : '${_user!['name']}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _user == null
              ? ErrorState(_error ?? 'Could not load this user', onRetry: _load)
              : _content(),
    );
  }

  Widget _profileCard() {
    final c = context.colors;
    final u = _user!;
    final isResident = u['role'] == 'user';
    final active = u['isActive'] == true;
    final warningCount = (u['warningCount'] as num?)?.toInt() ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            UserAvatar(url: u['avatarUrl'] as String?, name: '${u['name']}', radius: 46),
            const SizedBox(height: 12),
            Text('${u['name']}', style: Theme.of(context).textTheme.titleLarge),
            Text('${u['email']}', style: TextStyle(color: c.muted)),
            const SizedBox(height: 10),
            StatusChip.status(active ? 'active' : 'suspended'),
            const SizedBox(height: 14),
            _row('Role', _text(isResident ? 'Resident' : 'Administrator')),
            _row('Warnings', _text('$warningCount')),
            _row('Points', Text(formatNumber((u['pointsBalance'] as num).toInt()), style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDark))),
            _row('Submissions', _text('${u['submissions']} (${u['approved']} approved)')),
            _row('Joined', _text(formatDate(u['createdAt'] as String?))),
            _row('Last login', _text(formatDate(u['lastLoginAt'] as String?))),
            if (isResident) ...[
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _busy ? null : _adjust,
                  icon: const Icon(Icons.star_outline_rounded),
                  label: const Text('Adjust points'),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _busy ? null : _warn,
                      style: FilledButton.styleFrom(backgroundColor: c.warnSoft, foregroundColor: c.warn),
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: const Text('Warn'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: _busy ? null : _toggleActive,
                      style: FilledButton.styleFrom(
                        backgroundColor: active ? c.dangerSoft : c.successSoft,
                        foregroundColor: active ? c.danger : c.success,
                      ),
                      icon: Icon(active ? Icons.block : Icons.check_circle_outline),
                      label: Text(active ? 'Suspend' : 'Reactivate'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _activity() {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_warnings.isNotEmpty) ...[
          const SectionHeader('Warnings'),
          for (final w in _warnings)
            AppRow(
              leading: const IconTile(Icons.warning_amber_rounded, tone: Tone.warn),
              title: '${w['reason']}',
              subtitle: '${formatDate(w['createdAt'] as String?)} - by ${w['adminName'] ?? 'an administrator'}',
            ),
        ],
        const SectionHeader('Recent point activity'),
        if (_tx.isEmpty)
          const EmptyState(icon: Icons.star_outline_rounded, title: 'No point activity yet')
        else
          for (final t in _tx)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    IconTile((t['amount'] as num) >= 0 ? Icons.add : Icons.card_giftcard, tone: (t['amount'] as num) >= 0 ? Tone.success : Tone.neutral),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${t['type']}'.replaceFirst('${t['type']}'[0], '${t['type']}'[0].toUpperCase()), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          if ((t['note'] as String?)?.isNotEmpty == true) Text('${t['note']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
                          Text('${formatDate(t['createdAt'] as String?)}  -  Balance ${t['balanceAfter']}', style: TextStyle(fontSize: 12, color: c.faint)),
                        ],
                      ),
                    ),
                    Text(
                      '${(t['amount'] as num) >= 0 ? '+' : ''}${t['amount']}',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: (t['amount'] as num) >= 0 ? c.success : context.scheme.onSurface),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Widget _content() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 820) return Column(children: [_profileCard(), _activity()]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 380, child: _profileCard()),
              const SizedBox(width: 20),
              Expanded(child: _activity()),
            ],
          );
        }),
      ],
    );
  }
}
