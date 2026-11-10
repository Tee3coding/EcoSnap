import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/community/profile_view.dart';
import 'package:ecosnap/features/community/report_actions.dart';

// Another resident's profile, opened from a post, a notification, or a follower list
class UserProfileScreen extends StatefulWidget {
  final int userId;
  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  String _name = '';

  // Report and block in a bottom sheet, as in the design
  Future<void> _menu() async {
    final auth = context.read<AuthProvider>();
    final c = context.colors;
    final navigator = Navigator.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.flag_outlined, color: c.muted),
                title: const Text('Report this person', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, 'report'),
              ),
              ListTile(
                leading: Icon(Icons.block_outlined, color: c.danger),
                title: Text('Block this person', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.danger)),
                onTap: () => Navigator.pop(ctx, 'block'),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(backgroundColor: c.surfaceAlt, foregroundColor: ctx.scheme.onSurface),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'report') {
      await reportContent(context, auth.api, type: 'user', id: widget.userId);
    } else {
      final blocked = await blockUser(context, auth.api, userId: widget.userId, name: _name.isEmpty ? 'this person' : _name);
      if (blocked) navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMe = context.read<AuthProvider>().user?.id == widget.userId;
    return Scaffold(
      appBar: AppBar(
        title: Text(_name.isEmpty ? 'Profile' : _name, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [if (!isMe) IconButton(icon: const Icon(Icons.more_vert), tooltip: 'More', onPressed: _menu)],
      ),
      body: ProfileView(userId: widget.userId, onName: (n) => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && n != _name) setState(() => _name = n);
          })),
    );
  }
}
