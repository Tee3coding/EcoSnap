import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/locations/location_form_dialog.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Admin: the drop-off points residents see. Add, edit, hide or delete them.
class AdminLocationsPage extends StatefulWidget {
  const AdminLocationsPage({super.key});

  @override
  State<AdminLocationsPage> createState() => _AdminLocationsPageState();
}

class _AdminLocationsPageState extends State<AdminLocationsPage> {
  late Future<Map<String, dynamic>> _future;
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;
  Future<Map<String, dynamic>> _load() => _api.get('/admin/locations');
  void _reload() => setState(() { _future = _load(); });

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
    final data = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => const LocationFormDialog());
    if (data == null || !mounted) return;
    await _run(() => _api.post('/admin/locations', data), 'Location added.');
  }

  Future<void> _edit(Map<String, dynamic> l) async {
    final data = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => LocationFormDialog(location: l));
    if (data == null || !mounted) return;
    if (data['delete'] == true) {
      final ok = await askConfirm(context, title: 'Delete this location?', subtitle: '${l['name']}', message: 'Residents will no longer see it. This cannot be undone.', confirmLabel: 'Delete', danger: true);
      if (!ok || !mounted) return;
      await _run(() => _api.delete('/admin/locations/${l['id']}'), 'Location deleted.');
      return;
    }
    await _run(() => _api.patch('/admin/locations/${l['id']}', data), 'Location updated.');
  }

  Future<void> _toggle(Map<String, dynamic> l) =>
      _run(() => _api.patch('/admin/locations/${l['id']}', {'isActive': l['isActive'] != true}), l['isActive'] == true ? 'Location hidden.' : 'Location is visible again.');

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      actions: [AdminActionButton('Add location', icon: Icons.add, filled: true, onPressed: _busy ? null : _add)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final all = (snap.data!['locations'] as List).cast<Map<String, dynamic>>();
              final items = [for (final l in all) if (_query.isEmpty || '${l['name']} ${l['area']} ${l['address']}'.toLowerCase().contains(_query)) l];
              if (all.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.place_outlined, title: 'No locations yet', hint: 'Tap "Add location" to create the first one.'));
              if (items.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.search_off, title: 'Nothing matches'));
              return AdminTable(
                headers: const ['NAME', 'AREA', 'ACCEPTS', 'HOURS', 'STATUS', 'VISIBLE'],
                flex: const [4, 2, 4, 3, 2, 1],
                minWidth: 940,
                onTap: [for (final l in items) () => _edit(l)],
                rows: [
                  for (final l in items)
                    [
                      Text('${l['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('${l['area']}', style: TextStyle(color: c.muted, fontSize: 15)),
                      Wrap(spacing: 6, runSpacing: 4, children: [for (final a in ((l['accepts'] as List?) ?? const []).cast<String>()) StatusChip(prettyCategory(a), tone: Tone.neutral)]),
                      Text('${l['hours'] ?? '-'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 14.5)),
                      l['isOpen'] == null ? Text('-', style: TextStyle(color: c.faint)) : StatusChip(l['isOpen'] == true ? 'Open' : 'Closed', tone: l['isOpen'] == true ? Tone.success : Tone.neutral),
                      Switch(value: l['isActive'] == true, onChanged: _busy ? null : (_) => _toggle(l)),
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
