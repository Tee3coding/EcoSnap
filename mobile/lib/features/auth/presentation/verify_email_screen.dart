import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/code_boxes.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Shown after registering (or when logging in before confirming): the 6-digit code that was emailed.
// A right code logs the person in and closes every page above the app.
class VerifyEmailScreen extends StatefulWidget {
  final String email;
  const VerifyEmailScreen({super.key, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_code.text.trim().length != 6) {
      setState(() => _error = 'The code has 6 digits');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await context.read<AuthProvider>().verifyEmail(widget.email, _code.text.trim());
      navigator.popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<AuthProvider>().resendVerification(widget.email);
      _code.clear();
      messenger.showSnackBar(const SnackBar(content: Text('A new code is on its way.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              const Align(alignment: Alignment.centerLeft, child: IconTile(Icons.mark_email_read_outlined, tone: Tone.success, size: 72)),
              const SizedBox(height: 22),
              const Text('Confirm your email', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('We sent a 6-digit code to ${widget.email}. It works for 15 minutes.', style: TextStyle(color: c.muted, fontSize: 16, height: 1.4)),
              const SizedBox(height: 26),
              CodeBoxes(controller: _code, focusNode: _focus, onChanged: () => setState(() => _error = null), onComplete: _verify),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: c.danger)),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _busy ? null : _verify,
                child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Confirm email'),
              ),
              const SizedBox(height: 6),
              TextButton(onPressed: _busy ? null : _resend, child: const Text('Send a new code')),
            ],
          ),
        ),
      ),
    );
  }
}
