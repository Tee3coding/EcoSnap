import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/users/adjust_points_dialog.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// An administrator's view of one account: details, points, warnings, and the actions
// Adjust points, Warn, and Suspend / Reactivate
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
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
  }

  Future<void> _adjust() async {
    final u = _user!;
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => AdjustPointsDialog(name: u['name'] as String, balance: (u['pointsBalance'] as num).toInt()),
    );
    if (data == null || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/admin/users/${widget.userId}/points', data);
      messenger.showSnackBar(SnackBar(content: Text('Points adjusted for ${u['name']}')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _warn() async {
    final u = _user!;
    final reason = await askReason(
      context,
      title: 'Warn ${u['name']}',
      subtitle: 'The resident receives this as a notification',
      confirmLabel: 'Send warning',
      hint: 'What did they do wrong? (at least 3 characters)',
      danger: false,
    );
    if (reason == null || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await _api.post('/admin/users/${widget.userId}/warn', {'reason': reason});
      messenger.showSnackBar(SnackBar(content: Text('Warning sent. This resident now has ${res['result']['warningCount']} warning(s).')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleActive() async {
    final u = _user!;
    final active = u['isActive'] == true;
    final ok = await askConfirm(
      context,
      title: active ? 'Suspend account' : 'Reactivate account',
      subtitle: '${u['name']}',
      message: active ? 'They will be signed out and cannot log in until reactivated.' : 'They will be able to log in again.',
      confirmLabel: active ? 'Suspend' : 'Reactivate',
      danger: active,
    );
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.patch('/admin/users/${widget.userId}/status', {'isActive': !active});
      messenger.showSnackBar(SnackBar(content: Text(active ? 'Account suspended.' : 'Account reactivated.')));
      await _load();
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _fact(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Text(label, style: TextStyle(color: context.colors.muted, fontSize: 14.5)),
            const Spacer(),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      title: _user == null ? 'User' : '${_user!['name']}',
      child: _loading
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

    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 32, 28, 28),
      child: Column(
        children: [
          LetterAvatar(name: '${u['name']}', url: u['avatarUrl'] as String?, radius: 62),
          const SizedBox(height: 16),
          Text('${u['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          Text('${u['email']}', style: TextStyle(color: c.muted)),
          const SizedBox(height: 12),
          adminChip(context, active ? 'active' : 'suspended'),
          const SizedBox(height: 26),
          _fact('Points', formatNumber((u['pointsBalance'] as num).toInt())),
          _fact('Submissions', '${u['submissions']} (${u['approved']} approved)'),
          _fact('Warnings', '$warningCount'),
          _fact('Joined', formatLongDate(u['createdAt'] as String?)),
          _fact('Last login', formatLastSeen(u['lastLoginAt'] as String?)),
          if (isResident) ...[
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              child: SoftButton('Adjust points', tone: SoftTone.success, icon: Icons.star_outline_rounded, expand: true, onPressed: _busy ? null : _adjust),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: SoftButton('Warn', icon: Icons.warning_amber_rounded, expand: true, onPressed: _busy ? null : _warn)),
                const SizedBox(width: 12),
                Expanded(
                  child: SoftButton(
                    active ? 'Suspend' : 'Reactivate',
                    tone: active ? SoftTone.danger : SoftTone.success,
                    icon: active ? Icons.block : Icons.check_circle_outline,
                    expand: true,
                    onPressed: _busy ? null : _toggleActive,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _activityTitle(Map<String, dynamic> t) {
    final note = (t['note'] as String?)?.trim();
    final type = '${t['type']}';
    final label = type.isEmpty ? '' : type[0].toUpperCase() + type.substring(1);
    if (note == null || note.isEmpty) return label;
    if (type == 'adjustment') return 'Adjusted by admin: $note';
    return note[0].toUpperCase() + note.substring(1); // earn and redeem notes already read well

  }

  Widget _activity() {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_tx.isEmpty)
          const AdminCard(child: EmptyState(icon: Icons.star_outline_rounded, title: 'No point activity yet'))
        else
          AdminTable(
            headers: const ['ACTIVITY', 'POINTS', 'WHEN'],
            flex: const [6, 2, 2],
            minWidth: 520,
            rows: [
              for (final t in _tx)
                [
                  Text(_activityTitle(t), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                  Text('${(t['amount'] as num) >= 0 ? '+' : ''}${t['amount']}',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: (t['amount'] as num) >= 0 ? c.success : c.muted)),
                  Text(formatLastSeen(t['createdAt'] as String?), style: TextStyle(color: c.muted, fontSize: 15)),
                ],
            ],
          ),
        if (_warnings.isNotEmpty) ...[
          const SizedBox(height: 20),
          AdminCard(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Warnings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                for (final w in _warnings)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        const IconTile(Icons.warning_amber_rounded, tone: Tone.warn),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${w['reason']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text('${formatShort(w['createdAt'] as String?)} - by ${w['adminName'] ?? 'an administrator'}', style: TextStyle(color: c.muted, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _content() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
      children: [
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 820) return Column(children: [_profileCard(), const SizedBox(height: 20), _activity()]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: _profileCard()),
              const SizedBox(width: 20),
              Expanded(flex: 4, child: _activity()),
            ],
          );
        }),
      ],
    );
  }
}
