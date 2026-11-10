import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format_history.dart';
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
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        width: 74,
        height: 74,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
      ),
    );
  }

  // Days until the voucher expires (negative when it already has)
  int? _daysLeft(String? iso) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return null;
    return d.difference(DateTime.now()).inDays;
  }

  Widget _ticket(Map<String, dynamic> v) {
    final c = context.colors;
    final status = v['status'] as String;
    final active = status == 'issued';
    final code = v['voucherCode'] as String;
    final left = _daysLeft(v['expiresAt'] as String?);
    final soon = active && left != null && left <= 7;

    // second line: "Expires in 3 days" / "Expires 20 Dec" / "Used on 2 Nov"
    String when;
    Color whenColor = c.muted;
    if (status == 'used') {
      when = 'Used';
    } else if (status == 'expired') {
      when = 'Expired ${formatRelativeDay(v['expiresAt'] as String?, withTime: false)}';
    } else if (soon) {
      when = left <= 0 ? 'Expires today' : 'Expires in $left ${left == 1 ? 'day' : 'days'}';
      whenColor = c.warn;
    } else {
      when = 'Expires ${formatRelativeDay(v['expiresAt'] as String?, withTime: false)}'.replaceFirst('Today', 'today');
    }

    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _thumb(v['imageUrl'] as String?),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(v['rewardName'] as String, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(when, style: TextStyle(fontSize: 14, color: whenColor)),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: active ? StatusChip('Active', tone: soon ? Tone.warn : Tone.success) : StatusChip(status == 'used' ? 'Used' : 'Expired', tone: status == 'used' ? Tone.neutral : Tone.danger),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              // dashed tear-off line, then the code and the copy button
              LayoutBuilder(builder: (context, box) {
                final n = (box.maxWidth / 9).floor();
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [for (var i = 0; i < n; i++) Container(width: 5, height: 1.5, color: c.line)],
                );
              }),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      code,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: active ? c.success : c.faint),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.copy_outlined, size: 22, color: c.muted),
                    tooltip: 'Copy code',
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await Clipboard.setData(ClipboardData(text: code));
                      messenger.showSnackBar(const SnackBar(content: Text('Code copied')));
                    },
                  ),
                ],
              ),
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
