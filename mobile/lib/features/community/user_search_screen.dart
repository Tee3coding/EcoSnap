import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_row_tile.dart';
import 'package:ecosnap/shared/utils/recent_searches.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Find residents by name and follow them. Nothing is listed until something is typed;
// before that the recent searches (newest first, at most 8) are shown.
class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  late final RecentSearches _recent = RecentSearches('recent_people_searches_${context.read<AuthProvider>().user?.id}'); // one list per account
  final _query = TextEditingController();
  List<String> _recents = [];
  Timer? _debounce;
  List<Map<String, dynamic>> _items = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _recent.load().then((v) {
      if (mounted) setState(() => _recents = v);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().isEmpty) {
      setState(() {
        _items = [];
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() => _loading = true);
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final term = _query.text.trim();
    if (term.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await context.read<AuthProvider>().api.get('/community/users?search=${Uri.encodeQueryComponent(term)}');
      if (!mounted || term != _query.text.trim()) return; // the text changed while waiting
      setState(() {
        _items = (data['items'] as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  void _remember() {
    final t = _query.text.trim();
    if (t.isEmpty) return;
    _recent.add(t).then((v) {
      if (mounted) setState(() => _recents = v);
    });
  }

  Widget _recentList() {
    final c = context.colors;
    if (_recents.isEmpty) {
      return const EmptyState(icon: Icons.person_search, title: 'Find people', hint: 'Type a name to search.');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('Recent', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
        for (final r in _recents)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              _query.text = r;
              _query.selection = TextSelection.collapsed(offset: r.length);
              _onChanged(r);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.history, color: c.faint),
                  const SizedBox(width: 16),
                  Expanded(child: Text(r, style: const TextStyle(fontSize: 16))),
                  IconButton(
                    icon: Icon(Icons.close, color: c.faint),
                    tooltip: 'Remove',
                    onPressed: () => _recent.remove(r).then((v) {
                      if (mounted) setState(() => _recents = v);
                    }),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final typed = _query.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Find people')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _query,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                _remember();
                _search();
              },
              decoration: InputDecoration(
                hintText: 'Search by name',
                filled: true,
                fillColor: context.colors.surfaceAlt,
                prefixIcon: Icon(Icons.search, color: context.colors.muted),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.scheme.primary, width: 1.5)),
              ),
            ),
          ),
          Expanded(
            child: !typed
                ? _recentList()
                : _loading
                    ? const SkeletonList(rowHeight: 64)
                    : _error != null
                        ? ErrorState(_error!, onRetry: _search)
                        : _items.isEmpty
                            ? const EmptyState(icon: Icons.person_search, title: 'No one found', hint: 'Try a different name.')
                            : ListView.builder(
                                itemCount: _items.length,
                                itemBuilder: (context, i) {
                                  final u = _items[i];
                                  return UserRowTile(
                                    user: u,
                                    onTap: () {
                                      _remember();
                                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt())));
                                    },
                                  );
                                },
                              ),
          ),
        ],
      ),
    );
  }
}
