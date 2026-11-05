import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/admin/analytics/analytics_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class AdminAnalyticsPage extends StatefulWidget {
  const AdminAnalyticsPage({super.key});

  @override
  State<AdminAnalyticsPage> createState() => _AdminAnalyticsPageState();
}

class _AdminAnalyticsPageState extends State<AdminAnalyticsPage> {
  String _period = 'week'; // 'week' = Monday to Sunday, 'month' = a calendar month
  int _offset = 0; // 0 = this week/month, 1 = the one before, and so on
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      context.read<AuthProvider>().api.get('/admin/analytics?period=$_period&offset=$_offset');

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  void _move(int delta) {
    final next = _offset + delta;
    if (next < 0 || next > 36) return;
    setState(() {
      _offset = next;
      _future = _load();
    });
  }

  String _pct(num? v) => v == null ? '-' : '${(v * 100).round()}%';
  String _hours(num? v) => v == null ? '-' : '${v.toStringAsFixed(1)} h';
  String _ms(num? v) => v == null ? '-' : '${v.round()} ms';
  int _i(Object? v) => (v as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final thisLabel = _period == 'week' ? 'This week' : 'This month';
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Row(
              children: [
                Text('Analytics', style: Theme.of(context).textTheme.headlineSmall),
                const Spacer(),
                IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'week', label: Text('Week')),
                ButtonSegment(value: 'month', label: Text('Month')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() {
                _period = s.first;
                _offset = 0;
                _future = _load();
              }),
            ),
            const SizedBox(height: 8),
            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                final label = snap.hasData ? '${snap.data!['label']}' : '...';
                return Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      tooltip: _period == 'week' ? 'Previous week' : 'Previous month',
                      onPressed: () => _move(1),
                    ),
                    Expanded(
                      child: Text(label,
                          textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      tooltip: _period == 'week' ? 'Next week' : 'Next month',
                      onPressed: _offset == 0 ? null : () => _move(-1),
                    ),
                    if (_offset > 0) TextButton(onPressed: () => _move(-_offset), child: Text(thisLabel)),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(48),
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
                return _content(snap.data!);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(Map<String, dynamic> d) {
    final s = d['summary'] as Map<String, dynamic>;
    final ai = d['aiAgreement'] as Map<String, dynamic>;
    final red = d['redemptions'] as Map<String, dynamic>;
    final gem = d['gemini'] as Map<String, dynamic>;
    final daily = (d['daily'] as List).cast<Map<String, dynamic>>();
    final cats = (d['byCategory'] as List).cast<Map<String, dynamic>>();
    final top = (d['topResidents'] as List).cast<Map<String, dynamic>>();
    final rewards = (red['topRewards'] as List).cast<Map<String, dynamic>>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${d['start']} to ${d['end']}', style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            KpiCard(icon: Icons.photo_library, label: 'Submissions', value: '${_i(s['submissions'])}'),
            KpiCard(icon: Icons.check_circle, label: 'Approved', value: '${_i(s['approved'])}', color: Colors.green),
            KpiCard(icon: Icons.hourglass_top, label: 'Waiting', value: '${_i(s['waiting'])}', color: Colors.orange),
            KpiCard(icon: Icons.smart_toy_outlined, label: 'Auto-rejected', value: '${_i(s['autoRejected'])}', color: Colors.red),
            KpiCard(icon: Icons.cancel, label: 'Rejected by admin', value: '${_i(s['adminRejected'])}', color: Colors.red),
            KpiCard(icon: Icons.recycling, label: 'Items recycled', value: '${_i(s['itemsRecycled'])}'),
            KpiCard(icon: Icons.stars, label: 'Points issued', value: '${_i(s['pointsIssued'])}'),
            KpiCard(icon: Icons.redeem, label: 'Points spent', value: '${_i(red['pointsSpent'])}'),
            KpiCard(icon: Icons.people, label: 'Active residents', value: '${_i(s['activeResidents'])}'),
            KpiCard(icon: Icons.person_add_alt, label: 'New residents', value: '${_i(s['newResidents'])}'),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Submissions per day',
          subtitle: 'Hover over a bar for the details',
          child: DailyChart(days: daily),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'How the AI is doing',
          subtitle: 'Agreement is measured on photos an administrator approved in this period.',
          child: Column(
            children: [
              InfoRow('AI category confirmed by the admin',
                  '${_pct(ai['rate'] as num?)}  (${_i(ai['agreed'])} of ${_i(ai['approved'])})'),
              InfoRow('Average confidence when confirmed', _pct(ai['avgConfidenceAgreed'] as num?)),
              InfoRow('Average confidence when corrected', _pct(ai['avgConfidenceCorrected'] as num?)),
              InfoRow('Photos rejected automatically', _pct(s['autoRejectRate'] as num?)),
              InfoRow('Gemini calls / failed calls', '${_i(gem['attempts'])} / ${_i(gem['failedAttempts'])}'),
              InfoRow('Average Gemini response time', _ms(gem['avgLatencyMs'] as num?)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Operations',
          child: Column(
            children: [
              InfoRow('Approval rate (approved of all decided)', _pct(s['approvalRate'] as num?)),
              InfoRow('Average time to review', _hours(s['avgReviewHours'] as num?)),
              InfoRow('Rewards redeemed', '${_i(red['count'])}  (${_i(red['pointsSpent'])} points)'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Items recycled by category',
          child: BarList(rows: cats, labelKey: 'category', valueKey: 'items', labelFormat: prettyCategory),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Most active residents',
          child: top.isEmpty
              ? const Text('No data in this period')
              : Column(
                  children: [
                    for (var i = 0; i < top.length; i++)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: UserAvatar(url: top[i]['avatarUrl'] as String?, name: '${top[i]['name']}'),
                        title: Text('${i + 1}. ${top[i]['name']}'),
                        subtitle: Text('${top[i]['approved']} approved of ${top[i]['submissions']} submissions'),
                        trailing: Text('${top[i]['points']} pts',
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Popular rewards',
          child: BarList(rows: rewards, labelKey: 'name', valueKey: 'count'),
        ),
      ],
    );
  }
}
