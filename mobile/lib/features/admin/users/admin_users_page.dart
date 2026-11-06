import 'package:flutter/material.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/admin/users/user_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  final _search = TextEditingController();
  String _role = 'user';
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() {
    final q = Uri.encodeQueryComponent(_search.text.trim());
    return context.read<AuthProvider>().api.get('/admin/users?role=$_role&search=$q&limit=100');
  }

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _open(int id) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => UserDetailScreen(userId: id)));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox.shrink(),
              const Spacer(),
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            decoration: InputDecoration(
              labelText: 'Search by name or email',
              suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _reload),
            ),
            onSubmitted: (_) => _reload(),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
                showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'user', label: Text('Residents')),
              ButtonSegment(value: 'admin', label: Text('Admins')),
              ButtonSegment(value: 'all', label: Text('All')),
            ],
            selected: {_role},
            onSelectionChanged: (s) => setState(() {
              _role = s.first;
              _future = _load();
            }),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${snap.error}'),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: _reload, child: const Text('Retry')),
                      ],
                    ),
                  );
                }
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                if (items.isEmpty) return const EmptyState(icon: Icons.people_outline, title: 'No users found');
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final u = items[i];
                    final name = '${u['name']}';
                    Widget? trailing;
                    if (u['isActive'] != true) {
                      trailing = StatusChip.status('suspended');
                    } else if (u['role'] == 'admin') {
                      trailing = const StatusChip('Admin', tone: Tone.accent, icon: Icons.shield_outlined);
                    }
                    return Card(
                      child: ListTile(
                        leading: UserAvatar(url: u['avatarUrl'] as String?, name: name),
                        title: Text(name),
                        isThreeLine: true,
                        subtitle: Text(
                            '${u['email']}\n${u['pointsBalance']} points - ${u['submissions']} submissions (${u['approved']} approved)'),
                        trailing: trailing,
                        onTap: () => _open((u['id'] as num).toInt()),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}