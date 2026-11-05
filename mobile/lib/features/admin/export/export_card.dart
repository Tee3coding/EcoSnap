import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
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

  String _kind = 'submissions';
  DateTimeRange? _range;
  bool _busy = false;

  String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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
        messenger.showSnackBar(
            const SnackBar(content: Text('CSV copied to the clipboard. Paste it into a spreadsheet.')));
      }
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Export a report (CSV)', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: _kind,
                  items: [for (final e in _kinds.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: _busy ? null : (v) => setState(() => _kind = v!),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickRange,
                  icon: const Icon(Icons.date_range),
                  label: Text(_range == null ? 'All dates' : '${_date(_range!.start)} to ${_date(_range!.end)}'),
                ),
                if (_range != null)
                  IconButton(
                    tooltip: 'Clear dates',
                    icon: const Icon(Icons.close),
                    onPressed: _busy ? null : () => setState(() => _range = null),
                  ),
                FilledButton.icon(
                  onPressed: _busy ? null : _download,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.download),
                  label: const Text('Download'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
