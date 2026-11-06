import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/user_profile_screen.dart';
import 'package:ecosnap/features/community/user_row_tile.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Find residents by name and follow them. With nothing typed it shows newer residents.
class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _search);
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = Uri.encodeQueryComponent(_query.text.trim());
      final data = await context.read<AuthProvider>().api.get('/community/users?search=$q');
      if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final typed = _query.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Find people')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _query,
              onChanged: _onChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: const InputDecoration(
                hintText: 'Search by name',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const SkeletonList(rowHeight: 64)
                : _error != null
                    ? ErrorState(_error!, onRetry: _search)
                    : _items.isEmpty
                        ? EmptyState(icon: Icons.person_search, title: typed ? 'No one found' : 'No other residents yet', hint: typed ? 'Try a different name.' : null)
                        : ListView.builder(
                            itemCount: _items.length,
                            itemBuilder: (context, i) {
                              final u = _items[i];
                              return UserRowTile(
                                user: u,
                                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => UserProfileScreen(userId: (u['id'] as num).toInt()))),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
