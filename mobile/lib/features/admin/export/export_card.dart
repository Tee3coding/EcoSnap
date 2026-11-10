import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/file_download.dart';

// Download a report as a CSV file (opens in Excel or Google Sheets)
class ExportCard extends StatefulWidget {
  const ExportCard({super.key});

  @override
  State<ExportCard> createState() => _ExportCardState();
}

class _ExportCardState extends State<ExportCard> {
  static const _kinds = {
    'submissions': 'Submissions',
    'redemptions': 'Redemptions',
    'points': 'Points ledger',
    'users': 'Users',
  };
  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  String _kind = 'submissions';
  DateTimeRange? _range;
  bool _busy = false;

  String _date(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _nice(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: _range,
    );
    if (picked != null) setState(() => _range = picked);
  }

  Future<void> _download() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final api = context.read<AuthProvider>().api;
      final query = _range == null ? '' : '?from=${_date(_range!.start)}&to=${_date(_range!.end)}';
      final bytes = await api.getBytes('/admin/export/$_kind$query');
      final name = 'ecosnap_$_kind${_range == null ? '' : '_${_date(_range!.start)}_to_${_date(_range!.end)}'}.csv';
      final saved = await saveBytes(name, bytes, 'text/csv');
      if (saved) {
        messenger.showSnackBar(SnackBar(content: Text('Downloaded $name')));
      } else {
        // Not on the website: copy the CSV text instead
        await Clipboard.setData(ClipboardData(text: utf8.decode(bytes, allowMalformed: true)));
        messenger.showSnackBar(const SnackBar(content: Text('CSV copied to the clipboard. Paste it into a spreadsheet.')));
      }
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Export a report', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text('Download as CSV for Excel or Sheets', style: TextStyle(fontSize: 13.5, color: c.muted)),
          const SizedBox(height: 22),
          LabeledField(
            'Report',
            child: DropdownButtonFormField<String>(
              initialValue: _kind,
              isExpanded: true,
              icon: const Icon(Icons.keyboard_arrow_down),
              items: [for (final e in _kinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
              onChanged: _busy ? null : (v) => setState(() => _kind = v!),
            ),
          ),
          const SizedBox(height: 16),
          LabeledField(
            'Dates',
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTheme.inputRadius),
              onTap: _busy ? null : _pickRange,
              child: InputDecorator(
                decoration: InputDecoration(
                  prefixIcon: Icon(Icons.calendar_today_outlined, color: c.muted, size: 20),
                  suffixIcon: _range == null
                      ? null
                      : IconButton(tooltip: 'Clear dates', icon: const Icon(Icons.close, size: 18), onPressed: _busy ? null : () => setState(() => _range = null)),
                ),
                child: Text(_range == null ? 'All dates' : '${_nice(_range!.start)} to ${_nice(_range!.end)}'),
              ),
            ),
          ),
          const SizedBox(height: 36),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 56)),
            onPressed: _busy ? null : _download,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.download, size: 20),
            label: const Text('Download CSV'),
          ),
        ],
      ),
    );
  }
}
