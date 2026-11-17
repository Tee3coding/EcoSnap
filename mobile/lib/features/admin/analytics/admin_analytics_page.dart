import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/analytics/analytics_widgets.dart';
import 'package:ecosnap/features/admin/dashboard/dashboard_page.dart' show StatTile, StatGrid;
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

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

  void _reload() => setState(() { _future = _load(); });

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

  // Two cards side by side on a wide screen, stacked on a narrow one
  Widget _pair(Widget a, Widget b, {int flexA = 1, int flexB = 1}) {
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 820) return Column(children: [a, const SizedBox(height: 20), b]);
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(flex: flexA, child: a), const SizedBox(width: 20), Expanded(flex: flexB, child: b)],
      );
    });
  }

  Widget _circleButton(IconData icon, String tip, VoidCallback? onTap) {
    return IconButton.filled(
      style: IconButton.styleFrom(
        backgroundColor: context.scheme.surface,
        foregroundColor: context.scheme.onSurface,
        disabledBackgroundColor: context.scheme.surface.withValues(alpha: 0.5),
        elevation: 2,
        shadowColor: context.scheme.shadow.withValues(alpha: 0.2),
        minimumSize: const Size(52, 52),
      ),
      icon: Icon(icon),
      tooltip: tip,
      onPressed: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PillTabs<String>(
                items: const [('week', 'Week'), ('month', 'Month')],
                value: _period,
                onChanged: (v) => setState(() {
                  _period = v;
                  _offset = 0;
                  _future = _load();
                }),
              ),
              FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (context, snap) {
                  final label = snap.hasData ? '${snap.data!['label']}' : '...';
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _circleButton(Icons.chevron_left, _period == 'week' ? 'Previous week' : 'Previous month', () => _move(1)),
                      SizedBox(width: 220, child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
                      _circleButton(Icons.chevron_right, _period == 'week' ? 'Next week' : 'Next month', _offset == 0 ? null : () => _move(-1)),
                      if (_offset > 0) TextButton(onPressed: () => _move(-_offset), child: Text(_period == 'week' ? 'This week' : 'This month')),
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              return _content(snap.data!, c);
            },
          ),
        ],
      ),
    );
  }

  Widget _content(Map<String, dynamic> d, AppColors c) {
    final s = d['summary'] as Map<String, dynamic>;
    final ai = d['aiAgreement'] as Map<String, dynamic>;
    final red = d['redemptions'] as Map<String, dynamic>;
    final gem = d['gemini'] as Map<String, dynamic>;
    final daily = (d['daily'] as List).cast<Map<String, dynamic>>();
    final cats = (d['byCategory'] as List).cast<Map<String, dynamic>>();
    final top = (d['topResidents'] as List).cast<Map<String, dynamic>>();
    final rewards = (red['topRewards'] as List).cast<Map<String, dynamic>>();

    final chart = SectionCard(
      title: 'Submissions per day',
      subtitle: 'Dark: approved. Pale: everything submitted that day. Hover a bar for the details.',
      child: DailyChart(days: daily),
    );
    final residents = SectionCard(
      title: 'Top residents',
      child: top.isEmpty
          ? Text('No data in this period', style: TextStyle(color: c.muted))
          : Column(
              children: [
                for (var i = 0; i < top.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        LetterAvatar(name: '${top[i]['name']}', url: top[i]['avatarUrl'] as String?, radius: 24),
                        const SizedBox(width: 14),
                        Expanded(child: Text('${i + 1}. ${top[i]['name']}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15.5))),
                        Text('${top[i]['points']} pts', style: TextStyle(fontWeight: FontWeight.w800, color: c.success)),
                      ],
                    ),
                  ),
              ],
            ),
    );
    final aiCard = SectionCard(
      title: 'How the AI is doing',
      subtitle: 'Measured on photos an administrator approved in this period.',
      child: Column(
        children: [
          InfoRow('AI category confirmed by the admin', '${_pct(ai['rate'] as num?)}  (${_i(ai['agreed'])} of ${_i(ai['approved'])})'),
          InfoRow('Average confidence when confirmed', _pct(ai['avgConfidenceAgreed'] as num?)),
          InfoRow('Average confidence when corrected', _pct(ai['avgConfidenceCorrected'] as num?)),
          InfoRow('Photos rejected automatically', _pct(s['autoRejectRate'] as num?)),
          InfoRow('Gemini calls / failed calls', '${_i(gem['attempts'])} / ${_i(gem['failedAttempts'])}'),
          InfoRow('Average Gemini response time', _ms(gem['avgLatencyMs'] as num?)),
        ],
      ),
    );
    final ops = SectionCard(
      title: 'Operations',
      child: Column(
        children: [
          InfoRow('Approval rate (approved of all decided)', _pct(s['approvalRate'] as num?)),
          InfoRow('Average time to review', _hours(s['avgReviewHours'] as num?)),
          InfoRow('Rewards redeemed', '${_i(red['count'])}  (${_i(red['pointsSpent'])} points)'),
        ],
      ),
    );
    final catCard = SectionCard(title: 'Items recycled by category', child: BarList(rows: cats, labelKey: 'category', valueKey: 'items', labelFormat: prettyCategory));
    final rewardCard = SectionCard(title: 'Popular rewards', child: BarList(rows: rewards, labelKey: 'name', valueKey: 'count'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatGrid(
          maxColumns: 4,
          tiles: [
            StatTile(icon: Icons.photo_camera_outlined, label: 'Submissions', value: '${_i(s['submissions'])}', tone: Tone.success),
            StatTile(icon: Icons.check_rounded, label: 'Approved', value: '${_i(s['approved'])}', tone: Tone.success),
            StatTile(icon: Icons.card_giftcard, label: 'Redemptions', value: '${_i(red['count'])}', tone: Tone.accent),
            StatTile(icon: Icons.people_outline, label: 'New residents', value: '${_i(s['newResidents'])}', tone: Tone.info),
          ],
        ),
        const SizedBox(height: 20),
        _pair(chart, residents, flexA: 6, flexB: 4),
        const SizedBox(height: 28),
        const Padding(padding: EdgeInsets.only(left: 4, bottom: 14), child: Text('More detail', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        StatGrid(
          tiles: [
            StatTile(icon: Icons.schedule, label: 'Waiting', value: '${_i(s['waiting'])}', tone: Tone.warn),
            StatTile(icon: Icons.smart_toy_outlined, label: 'Auto-rejected', value: '${_i(s['autoRejected'])}', tone: Tone.danger),
            StatTile(icon: Icons.close_rounded, label: 'Rejected by admin', value: '${_i(s['adminRejected'])}', tone: Tone.danger),
            StatTile(icon: Icons.recycling, label: 'Items recycled', value: '${_i(s['itemsRecycled'])}', tone: Tone.success),
            StatTile(icon: Icons.star_outline_rounded, label: 'Points issued', value: '${_i(s['pointsIssued'])}', tone: Tone.accent),
            StatTile(icon: Icons.redeem, label: 'Points spent', value: '${_i(red['pointsSpent'])}', tone: Tone.accent),
            StatTile(icon: Icons.people_outline, label: 'Active residents', value: '${_i(s['activeResidents'])}', tone: Tone.info),
          ],
        ),
        const SizedBox(height: 20),
        _pair(aiCard, ops),
        const SizedBox(height: 20),
        _pair(catCard, rewardCard),
      ],
    );
  }
}
