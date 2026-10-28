import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/rewards_management/reward_form_dialog.dart';
import 'package:ecosnap/features/admin/rewards_management/voucher_lookup_card.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class AdminRewardsPage extends StatefulWidget {
  const AdminRewardsPage({super.key});

  @override
  State<AdminRewardsPage> createState() => _AdminRewardsPageState();
}

class _AdminRewardsPageState extends State<AdminRewardsPage> {
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/rewards');

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _fail(ApiException e) async {
    if (e.status == 401) {
      await context.read<AuthProvider>().logout();
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _save(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
      if (mounted) _reload();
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

  Future<void> _add() async {
    final data = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => const RewardFormDialog());
    if (data == null || !mounted) return;
    await _save(() => _api.post('/admin/rewards', data), 'Reward added.');
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final data = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => RewardFormDialog(reward: r));
    if (data == null || !mounted) return;
    await _save(() => _api.patch('/admin/rewards/${r['id']}', data), 'Reward updated.');
  }

  Future<void> _toggle(Map<String, dynamic> r) async {
    final active = r['isActive'] == true;
    await _save(
      () => _api.patch('/admin/rewards/${r['id']}', {'isActive': !active}),
      active ? 'Reward hidden from residents.' : 'Reward is visible again.',
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final active = r['isActive'] == true;
    final description = (r['description'] as String?) ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(Icons.card_giftcard, color: active ? null : Colors.grey),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text('${r['name']}', style: Theme.of(context).textTheme.titleMedium),
                      ),
                      if (!active) ...[
                        const SizedBox(width: 8),
                        const Text('Hidden', style: TextStyle(color: Colors.red)),
                      ],
                    ],
                  ),
                  Text('${r['pointCost']} points - Stock ${r['stockQuantity']} - Redeemed ${r['redeemed']}'),
                  if (description.isNotEmpty)
                    Text(description, style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit',
              onPressed: _busy ? null : () => _edit(r),
            ),
            Tooltip(
              message: active ? 'Visible to residents' : 'Hidden from residents',
              child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(r)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            Text('Rewards', style: Theme.of(context).textTheme.headlineSmall),
            const Spacer(),
            FilledButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add),
              label: const Text('Add reward'),
            ),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
          ],
        ),
        const SizedBox(height: 16),
        const VoucherLookupCard(),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return Column(
                children: [
                  Text('${snap.error}'),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _reload, child: const Text('Retry')),
                ],
              );
            }
            final rewards = (snap.data!['rewards'] as List).cast<Map<String, dynamic>>();
            if (rewards.isEmpty) {
              return const Center(child: Text('No rewards yet. Tap "Add reward".'));
            }
            return Column(children: [for (final r in rewards) _card(r)]);
          },
        ),
      ],
    );
  }
}