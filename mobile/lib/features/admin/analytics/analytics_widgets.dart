import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';

// A white panel with a bold title (and an optional grey line under it)
class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const SectionCard({super.key, required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: TextStyle(color: context.colors.muted, fontSize: 13.5)),
          ],
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const InfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(color: context.colors.muted))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class BarList extends StatelessWidget {
  final List<Map<String, dynamic>> rows;
  final String labelKey;
  final String valueKey;
  final String Function(String)? labelFormat;
  final String emptyText;
  const BarList({
    super.key,
    required this.rows,
    required this.labelKey,
    required this.valueKey,
    this.labelFormat,
    this.emptyText = 'No data in this period',
  });

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return Text(emptyText, style: TextStyle(color: context.colors.muted));
    final maxValue = rows.fold<int>(1, (m, r) {
      final v = (r[valueKey] as num).toInt();
      return v > m ? v : m;
    });
    return Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    labelFormat == null ? '${r[labelKey]}' : labelFormat!('${r[labelKey]}'),
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: context.colors.muted),
                  ),
                ),
                Expanded(
                  child: LinearProgressIndicator(
                    value: (r[valueKey] as num) / maxValue,
                    minHeight: 12,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(width: 44, child: Text('${r[valueKey]}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w700))),
              ],
            ),
          ),
      ],
    );
  }
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

// One rounded bar per day: the pale bar is everything submitted, the dark part is what was approved
class DailyChart extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const DailyChart({super.key, required this.days});

  static const _height = 260.0;

  int _n(Map<String, dynamic> d, String key) => (d[key] as num).toInt();

  String _label(String day) {
    final d = DateTime.tryParse(day);
    if (d == null) return day;
    return days.length <= 7 ? _weekdays[d.weekday - 1] : day.substring(5);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (days.isEmpty) return Text('No data in this period', style: TextStyle(color: c.muted));
    final maxTotal = days.fold<int>(1, (m, d) => _n(d, 'total') > m ? _n(d, 'total') : m);
    final labelEvery = days.length <= 10 ? 1 : (days.length <= 31 ? 5 : 15);
    final gap = days.length <= 7 ? 12.0 : 3.0;
    double h(int n) => n / maxTotal * _height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in days)
                Expanded(
                  child: Tooltip(
                    message: '${d['day']}\n${_n(d, 'total')} submitted\n'
                        '${_n(d, 'approved')} approved, ${_n(d, 'rejected')} rejected, ${_n(d, 'waiting')} waiting',
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: gap / 2),
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: [
                          Container(
                            height: h(_n(d, 'total')),
                            decoration: BoxDecoration(color: c.successSoft, borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(10))),
                          ),
                          Container(
                            height: h(_n(d, 'approved')),
                            decoration: BoxDecoration(color: context.scheme.primary, borderRadius: BorderRadius.vertical(top: Radius.circular(_n(d, 'approved') == _n(d, 'total') ? 10 : 8), bottom: const Radius.circular(10))),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 18,
          child: Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: i % labelEvery == 0
                      ? OverflowBox(
                          minWidth: 0,
                          maxWidth: 80,
                          child: Text(_label(days[i]['day'] as String), softWrap: false, textAlign: TextAlign.center, style: TextStyle(fontSize: days.length <= 7 ? 13.5 : 11, color: c.muted)),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
