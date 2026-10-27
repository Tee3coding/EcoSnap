import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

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

  (String, Color) _statusInfo(String s) {
    switch (s) {
      case 'issued':
        return ('Active', Colors.green);
      case 'used':
        return ('Used', Colors.grey);
      case 'expired':
        return ('Expired', Colors.red);
      case 'cancelled':
        return ('Cancelled', Colors.red);
      default:
        return (s, Colors.grey);
    }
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
            final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
            if (items.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [SizedBox(height: 120), Center(child: Text('No vouchers yet'))],
              );
            }
            return ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final v = items[i];
                final (label, color) = _statusInfo(v['status'] as String);
                final code = v['voucherCode'] as String;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(v['rewardName'] as String,
                                  style: Theme.of(context).textTheme.titleMedium),
                            ),
                            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: SelectableText(
                                code,
                                style: const TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.bold, letterSpacing: 2),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.copy),
                              tooltip: 'Copy code',
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                await Clipboard.setData(ClipboardData(text: code));
                                messenger.showSnackBar(const SnackBar(content: Text('Code copied')));
                              },
                            ),
                          ],
                        ),
                        Text('Redeemed: ${formatDate(v['redeemedAt'] as String?)}'),
                        Text('Valid until: ${formatDate(v['expiresAt'] as String?)}'),
                        Text('${v['pointsSpent']} points spent'),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}