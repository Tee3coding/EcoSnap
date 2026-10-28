import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

class VoucherLookupCard extends StatefulWidget {
  const VoucherLookupCard({super.key});

  @override
  State<VoucherLookupCard> createState() => _VoucherLookupCardState();
}

class _VoucherLookupCardState extends State<VoucherLookupCard> {
  final _code = TextEditingController();
  Map<String, dynamic>? _voucher;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<void> _lookup() async {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _voucher = null;
    });
    try {
      final data = await _api.get('/admin/vouchers/${Uri.encodeComponent(code)}');
      if (mounted) {
        setState(() {
          _voucher = data['voucher'] as Map<String, dynamic>;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _markUsed() async {
    final v = _voucher!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark voucher as used'),
        content: Text('Mark ${v['voucherCode']} (${v['rewardName']}) as used? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Mark as used')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await _api.post('/admin/vouchers/${Uri.encodeComponent(v['voucherCode'] as String)}/use', {});
      messenger.showSnackBar(const SnackBar(content: Text('Voucher marked as used.')));
      if (mounted) {
        setState(() {
          _voucher = data['voucher'] as Map<String, dynamic>;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  (String, Color) _statusInfo(String s) {
    switch (s) {
      case 'issued':
        return ('Active', Colors.green);
      case 'used':
        return ('Used', Colors.grey);
      case 'expired':
        return ('Expired', Colors.red);
      default:
        return (s, Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = _voucher;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Voucher check', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                        labelText: 'Voucher code (ECO-XXXX-XXXX)', border: OutlineInputBorder()),
                    onSubmitted: (_) => _lookup(),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(onPressed: _busy ? null : _lookup, child: const Text('Look up')),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            if (v != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text('${v['rewardName']}', style: Theme.of(context).textTheme.titleMedium),
                  ),
                  Builder(builder: (context) {
                    final (label, color) = _statusInfo(v['status'] as String);
                    return Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold));
                  }),
                ],
              ),
              Text('Resident: ${v['userName']} (${v['userEmail']})'),
              Text('Redeemed: ${formatDate(v['redeemedAt'] as String?)}'),
              Text('Valid until: ${formatDate(v['expiresAt'] as String?)}'),
              Text('${v['pointsSpent']} points spent'),
              if (v['status'] == 'issued') ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _markUsed,
                  icon: const Icon(Icons.check),
                  label: const Text('Mark as used'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}