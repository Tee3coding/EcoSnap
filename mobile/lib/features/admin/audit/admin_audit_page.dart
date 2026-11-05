import 'dart:convert';
import 'package:flutter/material.dart';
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
              Text('Audit log', style: Theme.of(context).textTheme.headlineSmall),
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
                if (items.isEmpty) return const Center(child: Text('Nothing here yet'));
                final pages = (total / limit).ceil();
                return Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 6),
                        itemBuilder: (context, i) {
                          final e = items[i];
                          final actor = e['actor'] as Map<String, dynamic>?;
                          return Card(
                            child: ListTile(
                              isThreeLine: true,
                              title: Text('${_label(e['action'] as String)}  -  ${e['targetType']}'
                                  '${e['targetId'] != null ? ' #${e['targetId']}' : ''}'),
                              subtitle: Text(
                                '${actor == null ? 'System' : actor['name']} - ${formatDate(e['createdAt'] as String?)}\n'
                                '${_details(e['details'])}',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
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
