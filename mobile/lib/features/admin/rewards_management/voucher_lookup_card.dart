import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

// "Check a voucher": look a code up and mark it as used when the resident collects the reward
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
      if (mounted) setState(() => _voucher = data['voucher'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markUsed() async {
    final v = _voucher!;
    final ok = await askConfirm(
      context,
      title: 'Mark voucher as used',
      subtitle: '${v['voucherCode']}',
      message: 'Mark ${v['voucherCode']} (${v['rewardName']}) as used? This cannot be undone.',
      confirmLabel: 'Mark as used',
    );
    if (!ok || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await _api.post('/admin/vouchers/${Uri.encodeComponent(v['voucherCode'] as String)}/use', {});
      messenger.showSnackBar(const SnackBar(content: Text('Voucher marked as used.')));
      if (mounted) setState(() => _voucher = data['voucher'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = _voucher;
    final input = TextField(
      controller: _code,
      textCapitalization: TextCapitalization.characters,
      onSubmitted: (_) => _lookup(),
      decoration: InputDecoration(
        hintText: 'ECO-XXXX-XXXX',
        contentPadding: const EdgeInsets.symmetric(horizontal: 26, vertical: 18),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.scheme.primary, width: 1.5)),
      ),
    );
    final heading = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.qr_code_2, size: 38, color: c.accentDark),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Check a voucher', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.accentDark)),
            Text('Look up a code and mark it as used', style: TextStyle(color: c.accentDark)),
          ],
        ),
      ],
    );
    final button = FilledButton(onPressed: _busy ? null : _lookup, child: const Text('Look up'));

    return Container(
      padding: const EdgeInsets.fromLTRB(28, 22, 28, 22),
      decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(builder: (context, box) {
            if (box.maxWidth < 760) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [heading, const SizedBox(height: 14), input, const SizedBox(height: 12), button]);
            }
            return Row(children: [heading, const SizedBox(width: 40), Expanded(child: input), const SizedBox(width: 18), button, const SizedBox(width: 140)]);
          }),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: c.danger, fontWeight: FontWeight.w600)),
          ],
          if (v != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: context.scheme.surface, borderRadius: BorderRadius.circular(20)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('${v['rewardName']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                      adminChip(context, v['status'] as String),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Resident: ${v['userName']} (${v['userEmail']})', style: TextStyle(color: c.muted)),
                  Text('Redeemed: ${formatShort(v['redeemedAt'] as String?)}', style: TextStyle(color: c.muted)),
                  Text('Valid until: ${formatShort(v['expiresAt'] as String?)}', style: TextStyle(color: c.muted)),
                  Text('${v['pointsSpent']} points spent', style: TextStyle(color: c.muted)),
                  if (v['status'] == 'issued') ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(onPressed: _busy ? null : _markUsed, icon: const Icon(Icons.check, size: 18), label: const Text('Mark as used')),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
