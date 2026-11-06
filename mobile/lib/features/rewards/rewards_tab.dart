import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/rewards/vouchers_screen.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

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

  Future<void> _redeem(Map<String, dynamic> r, int balance) async {
    final name = r['name'] as String;
    final cost = (r['pointCost'] as num).toInt();
    final ok = await confirmSheet(
      context,
      title: 'Redeem $name?',
      message: '$cost points will be taken. You will have ${balance - cost} points left.',
      confirmLabel: 'Redeem',
      icon: Icons.card_giftcard,
    );
    if (!ok || !mounted) return;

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
    final c = context.colors;
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(color: c.successSoft, shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 34, color: c.success),
              ),
              const SizedBox(height: 16),
              Text('Voucher ready!', style: Theme.of(ctx).textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(red['rewardName'] as String, style: TextStyle(color: c.muted)),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20),
                decoration: BoxDecoration(
                  color: c.successSoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.success, width: 1.5),
                ),
                child: SelectableText(
                  code,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: 2, color: c.success),
                ),
              ),
              const SizedBox(height: 14),
              Text('Valid until ${formatDate(red['expiresAt'] as String?)}', style: TextStyle(color: c.muted)),
              Text('New balance: ${red['newBalance']} points', style: TextStyle(color: c.muted)),
              const SizedBox(height: 6),
              Text('This is a simulated voucher for the prototype.', style: TextStyle(color: c.faint, fontSize: 12)),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: code));
                        messenger.showSnackBar(const SnackBar(content: Text('Code copied')));
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy code'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _thumb(String? url) {
    final c = context.colors;
    final placeholder = Container(
      color: c.surfaceAlt,
      child: Center(child: Icon(Icons.card_giftcard, size: 40, color: c.faint)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1.35,
        child: url == null
            ? placeholder
            : Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r, int balance) {
    final c = context.colors;
    final cost = (r['pointCost'] as num).toInt();
    final inStock = r['inStock'] == true;
    final canAfford = balance >= cost;
    final description = (r['description'] as String?) ?? '';

    String status;
    Color statusColor;
    if (!inStock) {
      status = 'Out of stock';
      statusColor = c.danger;
    } else if (!canAfford) {
      status = 'Need ${cost - balance} more';
      statusColor = c.warn;
    } else {
      status = 'In stock: ${r['stockQuantity']}';
      statusColor = c.muted;
    }
    final enabled = inStock && canAfford && !_busy;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _thumb(r['imageUrl'] as String?),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  if (description.isNotEmpty) Text(description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
                  const SizedBox(height: 2),
                  Text(status, style: TextStyle(fontSize: 12, color: statusColor, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(40),
                  backgroundColor: enabled ? null : c.surfaceAlt,
                  foregroundColor: enabled ? null : c.muted,
                ),
                onPressed: enabled ? () => _redeem(r, balance) : null,
                child: Text('${formatNumber(cost)} pts'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const SkeletonList();
          if (snap.hasError) return ErrorState('${snap.error}', onRetry: _refresh);
          final balance = (snap.data!['balance'] as num).toInt();
          final rewards = (snap.data!['rewards'] as List).cast<Map<String, dynamic>>();

          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(22)),
                child: Row(
                  children: [
                    Icon(Icons.star_rounded, color: c.accent, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('You have', style: TextStyle(fontSize: 12, color: c.accentDark)),
                          Text('${formatNumber(balance)} points', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.accentDark)),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: c.accentDark),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VouchersScreen())),
                      icon: const Icon(Icons.confirmation_number_outlined, size: 18),
                      label: const Text('My vouchers'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (rewards.isEmpty)
                const EmptyState(icon: Icons.card_giftcard, title: 'No rewards right now', hint: 'Check back soon for new rewards.')
              else
                LayoutBuilder(
                  builder: (context, box) {
                    final cols = box.maxWidth >= 900 ? 4 : (box.maxWidth >= 600 ? 3 : 2);
                    const gap = 12.0;
                    final w = (box.maxWidth - gap * (cols - 1)) / cols;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [for (final r in rewards) SizedBox(width: w, child: _card(r, balance))],
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}
