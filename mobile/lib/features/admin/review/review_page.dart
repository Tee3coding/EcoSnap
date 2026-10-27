import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/admin/review/review_detail_screen.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key});

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  String _status = 'pending_review';
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      context.read<AuthProvider>().api.get('/admin/submissions?status=$_status&limit=50');

  void _reload() => setState(() => _future = _load());

  Future<void> _open(int id) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ReviewDetailScreen(submissionId: id)),
    );
    if (changed == true && mounted) _reload();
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
              Text('Submissions', style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'pending_review', label: Text('Waiting')),
              ButtonSegment(value: 'approved', label: Text('Approved')),
              ButtonSegment(value: 'rejected', label: Text('Rejected')),
            ],
            selected: {_status},
            onSelectionChanged: (s) => setState(() {
              _status = s.first;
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
                if (items.isEmpty) {
                  return const Center(child: Text('No submissions here'));
                }
                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _tile(items[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(Map<String, dynamic> s) {
    final status = s['status'] as String;
    final confidence = (s['confidence'] as num?)?.toDouble();
    final icon = status == 'approved'
        ? const Icon(Icons.check_circle, color: Colors.green)
        : status == 'rejected'
            ? const Icon(Icons.cancel, color: Colors.red)
            : const Icon(Icons.hourglass_top, color: Colors.orange);

    Widget? trailing;
    if (status == 'approved') {
      trailing = Text('+${s['pointsAwarded']} pts');
    } else if (status == 'pending_review' && s['lowConfidence'] == true) {
      trailing = const Text('Low confidence', style: TextStyle(color: Colors.orange));
    }

    return Card(
      child: ListTile(
        leading: icon,
        isThreeLine: true,
        title: Text(
          '#${s['id']}  ${prettyCategory(s['aiCategory'] as String?)}'
          '${confidence != null ? '  (${(confidence * 100).round()}%)' : ''}',
        ),
        subtitle: Text(
          '${s['userName']} - ${formatDate(s['submittedAt'] as String?)}\n'
          '${s['itemDescription'] ?? ''}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: trailing,
        onTap: () => _open((s['id'] as num).toInt()),
      ),
    );
  }
}