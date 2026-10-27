import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';

class RewardsTab extends StatefulWidget {
  final int reloadToken;
  final VoidCallback onRedeemed;
  const RewardsTab({super.key, required this.reloadToken, required this.onRedeemed});

  @override
  State<RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends State<RewardsTab> {
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(RewardsTab old) {
    super.didUpdateWidget(old);
    if (old.reloadToken != widget.reloadToken) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/rewards');

  Future<void> _refresh() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _redeem(Map<String, dynamic> r) async {
    final name = r['name'] as String;
    final cost = (r['pointCost'] as num).toInt();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Redeem reward'),
        content: Text('Spend $cost points on "$name"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Redeem')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _busy = true;
    });
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await auth.api.post('/rewards/${r['id']}/redeem', {});
      final red = data['redemption'] as Map<String, dynamic>;
      await auth.refreshUser();
      widget.onRedeemed();
      if (!mounted) return;
      await _showVoucher(red, messenger);
    } on ApiException catch (e) {
      if (e.status == 401) {
        await auth.logout();
        return;
      }
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      await _refresh();
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _showVoucher(Map<String, dynamic> red, ScaffoldMessengerState messenger) {
    final code = red['voucherCode'] as String;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reward redeemed'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(red['rewardName'] as String, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            const Text('Your voucher code'),
            const SizedBox(height: 4),
            SelectableText(
              code,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2),
            ),
            const SizedBox(height: 8),
            Text('Valid until ${formatDate(red['expiresAt'] as String?)}'),
            Text('New balance: ${red['newBalance']} points'),
            const SizedBox(height: 8),
            const Text('This is a simulated voucher for the prototype.',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              messenger.showSnackBar(const SnackBar(content: Text('Code copied')));
            },
            child: const Text('Copy code'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> r, int balance) {
    final cost = (r['pointCost'] as num).toInt();
    final inStock = r['inStock'] == true;
    final canAfford = balance >= cost;
    final description = (r['description'] as String?) ?? '';

    String status;
    Color statusColor = Colors.grey;
    if (!inStock) {
      status = 'Out of stock';
      statusColor = Colors.red;
    } else if (!canAfford) {
      status = 'Need ${cost - balance} more points';
      statusColor = Colors.orange;
    } else {
      status = 'In stock: ${r['stockQuantity']}';
      statusColor = Colors.green;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.card_giftcard),
                const SizedBox(width: 12),
                Expanded(child: Text(r['name'] as String, style: Theme.of(context).textTheme.titleMedium)),
                Text('$cost pts', style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(description),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(status, style: TextStyle(color: statusColor))),
                FilledButton(
                  onPressed: (inStock && canAfford && !_busy) ? () => _redeem(r) : null,
                  child: const Text('Redeem'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [SizedBox(height: 160), Center(child: CircularProgressIndicator())],
            );
          }
          if (snap.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 120),
                Center(child: Text('${snap.error}')),
                const SizedBox(height: 8),
                Center(child: FilledButton(onPressed: _refresh, child: const Text('Retry'))),
              ],
            );
          }
          final balance = (snap.data!['balance'] as num).toInt();
          final rewards = (snap.data!['rewards'] as List).cast<Map<String, dynamic>>();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.stars),
                  title: const Text('Your points'),
                  trailing: Text('$balance', style: Theme.of(context).textTheme.headlineSmall),
                ),
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.confirmation_number_outlined),
                  title: const Text('My vouchers'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const VouchersScreen())),
                ),
              ),
              const SizedBox(height: 8),
              if (rewards.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('No rewards available right now')),
                )
              else
                for (final r in rewards) _card(r, balance),
            ],
          );
        },
      ),
    );
  }
}