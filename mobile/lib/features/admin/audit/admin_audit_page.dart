import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Every action administrators took (approvals, point changes, moderation...), newest first
class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({super.key});

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  String _query = '';
  String? _action;
  int _page = 1;
  Timer? _debounce;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() {
    final q = <String, String>{
      'page': '$_page',
      'limit': '30',
      if (_action != null) 'action': _action!,
      if (_query.isNotEmpty) 'search': _query,
    };
    return context.read<AuthProvider>().api.get('/admin/audit?${Uri(queryParameters: q).query}');
  }

  void _reload({bool resetPage = false}) => setState(() {
        if (resetPage) _page = 1;
        _future = _load();
      });

  String _label(String action) => action.replaceAll('_', ' ');

  Tone _tone(String action) {
    if (action.startsWith('approve') || action.startsWith('create') || action.startsWith('unhide')) return Tone.success;
    if (action.startsWith('reject') || action.startsWith('delete') || action.startsWith('suspend')) return Tone.danger;
    if (action.startsWith('hide') || action.startsWith('send') || action.startsWith('warn')) return Tone.warn;
    return Tone.info;
  }

  // {"amount":1,"reason":"bonus","newBalance":2783}  ->  "amount: 1, reason: bonus, new balance: 2783"
  String _details(dynamic d) {
    if (d == null) return '-';
    if (d is String) return d.isEmpty ? '-' : d;
    if (d is Map) {
      final parts = <String>[];
      d.forEach((k, v) {
        if (v == null) return;
        final key = '$k'.replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]!.toLowerCase()}');
        parts.add('$key: $v');
      });
      return parts.isEmpty ? '-' : parts.join(', ');
    }
    return '$d';
  }

  Widget _circle(IconData icon, VoidCallback? onTap) => IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: context.scheme.surface,
          foregroundColor: context.scheme.onSurface,
          disabledBackgroundColor: context.scheme.surface.withValues(alpha: 0.5),
          elevation: 2,
          shadowColor: context.scheme.shadow.withValues(alpha: 0.2),
          minimumSize: const Size(50, 50),
        ),
        icon: Icon(icon),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminPage(
      searchHint: 'Search action, admin or target',
      onSearch: (v) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 400), () {
          if (!mounted) return;
          _query = v.trim();
          _reload(resetPage: true);
        });
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              final actions = snap.hasData ? (snap.data!['actions'] as List).cast<String>() : <String>[];
              return Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 360,
                  child: LabeledField(
                    'Action',
                    child: DropdownButtonFormField<String?>(
                      initialValue: actions.contains(_action) ? _action : null,
                      icon: const Icon(Icons.keyboard_arrow_down),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('All actions')),
                        for (final a in actions) DropdownMenuItem<String?>(value: a, child: Text(_label(a))),
                      ],
                      onChanged: (v) {
                        _action = v;
                        _reload(resetPage: true);
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
              final total = (snap.data!['total'] as num).toInt();
              final limit = (snap.data!['limit'] as num).toInt();
              if (items.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.history_edu_outlined, title: 'Nothing here yet'));
              final pages = (total / limit).ceil();
              return Column(
                children: [
                  AdminTable(
                    headers: const ['WHEN', 'ADMIN', 'ACTION', 'TARGET', 'DETAILS'],
                    flex: const [2, 3, 3, 3, 5],
                    minWidth: 900,
                    rows: [
                      for (final e in items)
                        [
                          Text(formatShort(e['createdAt'] as String?), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                          (e['actor'] as Map<String, dynamic>?) == null
                              ? const StatusChip('System')
                              : Text('${(e['actor'] as Map<String, dynamic>)['email'] ?? (e['actor'] as Map<String, dynamic>)['name']}', style: TextStyle(color: c.muted, fontSize: 14.5)),
                          StatusChip(_label(e['action'] as String), tone: _tone(e['action'] as String)),
                          Text('${e['targetType'] ?? ''}${e['targetId'] != null ? ' #${e['targetId']}' : ''}', style: TextStyle(color: c.muted, fontSize: 14.5)),
                          Text(_details(e['details']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 14.5)),
                        ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _circle(Icons.chevron_left, _page > 1 ? () { _page--; _reload(); } : null),
                      const SizedBox(width: 20),
                      Text('Page $_page of $pages ($total entries)', style: TextStyle(color: c.muted)),
                      const SizedBox(width: 20),
                      _circle(Icons.chevron_right, _page < pages ? () { _page++; _reload(); } : null),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
