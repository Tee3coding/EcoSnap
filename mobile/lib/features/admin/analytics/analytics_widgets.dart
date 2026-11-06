import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

class KpiCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? color;
  const KpiCard({super.key, required this.icon, required this.label, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 190,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color ?? Theme.of(context).colorScheme.primary),
              const SizedBox(height: 10),
              Text(value, style: Theme.of(context).textTheme.headlineSmall),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const SectionCard({super.key, required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: TextStyle(color: context.colors.muted, fontSize: 12.5)),
            ],
            const SizedBox(height: 12),
            child,
          ],
        ),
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
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: TextStyle(color: context.colors.muted))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.bold)),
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
    if (rows.isEmpty) return Text(emptyText);
    final maxValue = rows.fold<int>(1, (m, r) {
      final v = (r[valueKey] as num).toInt();
      return v > m ? v : m;
    });
    return Column(
      children: [
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 110,
                  child: Text(
                    labelFormat == null ? '${r[labelKey]}' : labelFormat!('${r[labelKey]}'),
                    overflow: TextOverflow.ellipsis,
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
                SizedBox(
                  width: 44,
                  child: Text('${r[valueKey]}', textAlign: TextAlign.right),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 12, color: color),
        const SizedBox(width: 6),
        Text(text),
      ],
    );
  }
}

// Stacked bars: approved (green), rejected (red), waiting (orange), one bar per day
class DailyChart extends StatelessWidget {
  final List<Map<String, dynamic>> days;
  const DailyChart({super.key, required this.days});

  static const _height = 160.0;

  int _n(Map<String, dynamic> d, String key) => (d[key] as num).toInt();

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) return const Text('No data in this period');
    final maxTotal = days.fold<int>(1, (m, d) => _n(d, 'total') > m ? _n(d, 'total') : m);
    final labelEvery = days.length <= 10 ? 1 : (days.length <= 31 ? 5 : 15);
    double h(int n) => n / maxTotal * _height;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Busiest day: $maxTotal submissions', style: TextStyle(color: context.colors.muted)),
        const SizedBox(height: 8),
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
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(height: h(_n(d, 'waiting')), color: context.colors.accent),
                          Container(height: h(_n(d, 'rejected')), color: context.colors.danger),
                          ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(6)), child: Container(height: h(_n(d, 'approved')), color: context.colors.success)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 16,
          child: Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: i % labelEvery == 0
                      ? OverflowBox(
                          maxWidth: 48,
                          child: Text(
                            (days[i]['day'] as String).substring(5),
                            softWrap: false,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 10),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          children: [
            _Legend(context.colors.success, 'Approved'),
            _Legend(context.colors.danger, 'Rejected'),
            _Legend(context.colors.accent, 'Waiting'),
          ],
        ),
      ],
    );
  }
}