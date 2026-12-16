import 'package:flutter/material.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  String _query = '';
  String _role = 'user';
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() {
    final q = Uri.encodeQueryComponent(_query);
    return context.read<AuthProvider>().api.get('/admin/users?role=$_role&search=$q&limit=100');
  }

  void _reload() => setState(() { _future = _load(); });

  Future<void> _open(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ColoredBox(color: Theme.of(context).scaffoldBackgroundColor, child: UserDetailScreen(userId: id))));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      searchHint: 'Search name or email',
      actions: [
        if (ExportButton.allowed(context)) ExportButton(kind: 'users', filters: {'role': _role, 'search': _query}),
      ],
      onSearch: (v) {
        _query = v.trim();
        _reload();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: PillTabs<String>(
              items: const [('user', 'Residents'), ('admin', 'Admins'), ('all', 'All')],
              value: _role,
              onChanged: (v) => setState(() {
                _role = v;
                _future = _load();
              }),
            ),
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
              if (items.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.people_outline, title: 'No users found'));
              return AdminTable(
                headers: const ['USER', 'POINTS', 'SUBMISSIONS', 'WARNINGS', 'STATUS', 'LAST LOGIN'],
                flex: const [5, 2, 3, 2, 2, 2],
                minWidth: 820,
                onTap: [for (final u in items) () => _open((u['id'] as num).toInt())],
                rows: [
                  for (final u in items)
                    [
                      NameCell(name: '${u['name']}', email: u['email'] as String?, avatarUrl: u['avatarUrl'] as String?),
                      Text(formatNumber((u['pointsBalance'] as num).toInt()), style: TextStyle(color: c.muted, fontSize: 15)),
                      Text('${u['submissions']} (${u['approved']} approved)', style: TextStyle(color: c.muted, fontSize: 15)),
                      Text('${u['warningCount'] ?? 0}', style: TextStyle(color: c.muted, fontSize: 15)),
                      u['isActive'] != true
                          ? adminChip(context, 'suspended')
                          : (u['role'] == 'admin' ? const StatusChip('Admin', tone: Tone.accent) : adminChip(context, 'active')),
                      Text(formatLastSeen(u['lastLoginAt'] as String?), style: TextStyle(color: c.muted, fontSize: 15)),
                    ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
