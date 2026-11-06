import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

// Every action administrators took (approvals, point changes, moderation...), newest first
class AdminAuditPage extends StatefulWidget {
  const AdminAuditPage({super.key});

  @override
  State<AdminAuditPage> createState() => _AdminAuditPageState();
}

class _AdminAuditPageState extends State<AdminAuditPage> {
  final _search = TextEditingController();
  String? _action;
  int _page = 1;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _load() {
    final q = <String, String>{
      'page': '$_page',
      'limit': '30',
      if (_action != null) 'action': _action!,
      if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
    };
    return context.read<AuthProvider>().api.get('/admin/audit?${Uri(queryParameters: q).query}');
  }

  void _reload({bool resetPage = false}) => setState(() {
        if (resetPage) _page = 1;
        _future = _load();
      });

  String _label(String action) => action.replaceAll('_', ' ');

  Tone _tone(String action) {
    if (action.startsWith('approve') || action.startsWith('create')) return Tone.success;
    if (action.startsWith('reject') || action.startsWith('delete') || action.startsWith('hide')) return Tone.danger;
    if (action.startsWith('send')) return Tone.accent;
    return Tone.info;
  }

  String _details(dynamic d) {
    if (d == null) return '';
    if (d is String) return d;
    return const JsonEncoder().convert(d);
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
              const SizedBox.shrink(),
              const Spacer(),
              IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              final actions = snap.hasData ? (snap.data!['actions'] as List).cast<String>() : <String>[];
              return Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: _search,
                      decoration: const InputDecoration(
                          hintText: 'Search action, admin or target', prefixIcon: Icon(Icons.search), isDense: true),
                      onSubmitted: (_) => _reload(resetPage: true),
                    ),
                  ),
                  DropdownButton<String?>(
                    value: actions.contains(_action) ? _action : null,
                    hint: const Text('All actions'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('All actions')),
                      for (final a in actions) DropdownMenuItem<String?>(value: a, child: Text(_label(a))),
                    ],
                    onChanged: (v) {
                      _action = v;
                      _reload(resetPage: true);
                    },
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${snap.error}'),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _reload, child: const Text('Retry')),
                    ]),
                  );
                }
                final items = (snap.data!['items'] as List).cast<Map<String, dynamic>>();
                final total = (snap.data!['total'] as num).toInt();
                final limit = (snap.data!['limit'] as num).toInt();
                if (items.isEmpty) return const EmptyState(icon: Icons.history_edu_outlined, title: 'Nothing here yet');
                final pages = (total / limit).ceil();
                return Column(
                  children: [
                    Expanded(
                      child: Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                              child: Row(
                                children: [
                                  for (final h in const [['WHEN', 2], ['ADMIN', 2], ['ACTION', 3], ['TARGET', 2], ['DETAILS', 5]])
                                    Expanded(flex: h[1] as int, child: Text(h[0] as String, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.colors.faint))),
                                ],
                              ),
                            ),
                            const Divider(),
                            Expanded(
                              child: ListView.separated(
                                itemCount: items.length,
                                separatorBuilder: (context, index) => const Divider(indent: 20, endIndent: 20),
                                itemBuilder: (context, i) {
                                  final e = items[i];
                                  final actor = e['actor'] as Map<String, dynamic>?;
                                  final action = e['action'] as String;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.center,
                                      children: [
                                        Expanded(flex: 2, child: Text(formatDate(e['createdAt'] as String?), style: TextStyle(fontSize: 13, color: context.colors.muted))),
                                        Expanded(flex: 2, child: actor == null ? const Align(alignment: Alignment.centerLeft, child: StatusChip('System')) : Text('${actor['name']}', style: const TextStyle(fontWeight: FontWeight.w600))),
                                        Expanded(flex: 3, child: Align(alignment: Alignment.centerLeft, child: StatusChip(_label(action), tone: _tone(action)))),
                                        Expanded(flex: 2, child: Text('${e['targetType']}${e['targetId'] != null ? ' #${e['targetId']}' : ''}', style: TextStyle(fontSize: 13, color: context.colors.muted))),
                                        Expanded(flex: 5, child: Text(_details(e['details']), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: context.colors.muted))),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: _page > 1
                              ? () {
                                  _page--;
                                  _reload();
                                }
                              : null,
                        ),
                        Text('Page $_page of $pages  ($total entries)'),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: _page < pages
                              ? () {
                                  _page++;
                                  _reload();
                                }
                              : null,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
