import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

// Follow / Follow back / Following (tap to unfollow). The server notifies the other person.
class FollowButton extends StatefulWidget {
  final int userId;
  final String name;
  final bool isFollowing;
  final bool followsYou;
  final ValueChanged<Map<String, dynamic>>? onChanged;

  const FollowButton({
    super.key,
    required this.userId,
    required this.name,
    required this.isFollowing,
    required this.followsYou,
    this.onChanged,
  });

  @override
  State<FollowButton> createState() => _FollowButtonState();
}

class _FollowButtonState extends State<FollowButton> {
  late bool _following;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _following = widget.isFollowing;
  }

  @override
  void didUpdateWidget(FollowButton old) {
    super.didUpdateWidget(old);
    if (old.isFollowing != widget.isFollowing) _following = widget.isFollowing;
  }

  Future<void> _toggle() async {
    final api = context.read<AuthProvider>().api;
    final messenger = ScaffoldMessenger.of(context);

    if (_following) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Unfollow ${widget.name}?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Unfollow')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() {
      _busy = true;
    });
    try {
      final action = _following ? 'unfollow' : 'follow';
      final data = await api.post('/community/users/${widget.userId}/$action', {});
      if (!mounted) return;
      setState(() {
        _following = data['isFollowing'] == true;
      });
      widget.onChanged?.call(data);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = ButtonStyle(minimumSize: WidgetStateProperty.all(const Size(96, 38)), padding: WidgetStateProperty.all(const EdgeInsets.symmetric(horizontal: 16)));
    if (_following) {
      return FilledButton.tonal(
        style: compact.merge(FilledButton.styleFrom(backgroundColor: context.colors.surfaceAlt, foregroundColor: context.scheme.onSurface)),
        onPressed: _busy ? null : _toggle,
        child: const Text('Following'),
      );
    }
    return FilledButton(
      style: compact,
      onPressed: _busy ? null : _toggle,
      child: Text(widget.followsYou ? 'Follow back' : 'Follow'),
    );
  }
}
