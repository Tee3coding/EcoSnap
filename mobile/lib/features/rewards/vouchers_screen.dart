import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class VouchersScreen extends StatefulWidget {
  const VouchersScreen({super.key});

  @override
  State<VouchersScreen> createState() => _VouchersScreenState();
}

class _VouchersScreenState extends State<VouchersScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/me/redemptions');

  Future<void> _refresh() async {
    final f = _load();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  Widget _thumb(String? url) {
    final c = context.colors;
    final placeholder = Container(color: c.surfaceAlt, child: Icon(Icons.card_giftcard, color: c.faint));
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 64,
        height: 64,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
      ),
    );
  }

  Widget _ticket(Map<String, dynamic> v) {
    final c = context.colors;
    final status = v['status'] as String;
    final active = status == 'issued';
    final code = v['voucherCode'] as String;

    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _thumb(v['imageUrl'] as String?),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v['rewardName'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text('Valid until ${formatDate(v['expiresAt'] as String?)}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                        Text('${v['pointsSpent']} points spent', style: TextStyle(fontSize: 12, color: c.faint)),
                      ],
                    ),
                  ),
                  StatusChip.status(status),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                decoration: BoxDecoration(color: active ? c.successSoft : c.surfaceAlt, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        code,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: active ? c.success : c.muted),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 20),
                      tooltip: 'Copy code',
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await Clipboard.setData(ClipboardData(text: code));
                        messenger.showSnackBar(const SnackBar(content: Text('Code copied')));
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text('Redeemed ${formatDate(v['redeemedAt'] as String?)}', style: TextStyle(fontSize: 12, color: c.faint)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My vouchers')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) return const SkeletonList();
            if (snap.hasError) return ErrorState('${snap.error}', onRetry: _refresh);
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 60),
                  EmptyState(icon: Icons.confirmation_number_outlined, title: 'No vouchers yet', hint: 'Redeem a reward and its voucher will show up here.'),
                ],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, i) => _ticket(items[i]),
            );
          },
        ),
      ),
    );
  }
}
