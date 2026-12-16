import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/file_download.dart';

class ExportButton extends StatefulWidget {
  final String kind;
  final Map<String, String> filters;
  final String label;
  const ExportButton({super.key, required this.kind, this.filters = const {}, this.label = 'Export'});

  static bool allowed(BuildContext context) => context.read<AuthProvider>().user?.can('export') == true;

  @override
  State<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends State<ExportButton> {
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final api = context.read<AuthProvider>().api;
      final params = {for (final e in widget.filters.entries) if (e.value.trim().isNotEmpty) e.key: e.value.trim()};
      final query = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
      final bytes = await api.getBytes('/admin/export/${widget.kind}$query');
      final now = DateTime.now();
      final day = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final name = 'ecosnap_${widget.kind}_$day.csv';
      final saved = await saveBytes(name, bytes, 'text/csv');
      if (saved) {
        messenger.showSnackBar(SnackBar(content: Text('Downloaded $name')));
      } else {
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
    return AdminActionButton(_busy ? 'Exporting...' : widget.label, icon: Icons.download, onPressed: _busy ? null : _download);
  }
}
