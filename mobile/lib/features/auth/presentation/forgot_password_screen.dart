import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/auth_field.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

enum _Step { email, code, password }

// Three pages in one screen: 1) your email, 2) the 6-digit code (checked before going on),
// 3) the new password.
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  _Step _step = _Step.email;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _codeFocus.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<void> _sendCode({bool again = false}) async {
    final email = _email.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _error = 'Enter a valid email');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/auth/forgot-password', {'email': email});
      if (!mounted) return;
      setState(() {
        _step = _Step.code;
        _code.clear();
      });
      if (again) messenger.showSnackBar(const SnackBar(content: Text('A new code is on its way.')));
      WidgetsBinding.instance.addPostFrameCallback((_) => _codeFocus.requestFocus());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Checks the code with the server; only a right code opens the new-password page
  Future<void> _checkCode() async {
    if (_code.text.trim().length != 6) {
      setState(() => _error = 'The code has 6 digits');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.post('/auth/verify-reset-code', {'email': _email.text.trim(), 'code': _code.text.trim()});
      if (mounted) setState(() => _step = _Step.password);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_password.text.length < 8) {
      setState(() => _error = 'Password must be at least 8 characters');
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'The passwords do not match');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/auth/reset-password', {
        'email': _email.text.trim(),
        'code': _code.text.trim(),
        'newPassword': _password.text,
      });
      messenger.showSnackBar(const SnackBar(content: Text('Password changed. Please log in.')));
      navigator.pop(_email.text.trim());
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_step == _Step.email) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _step = _step == _Step.password ? _Step.code : _Step.email;
        _error = null;
      });
    }
  }

  // Six boxes that show the typed digits; one invisible field underneath does the typing
  Widget _codeBoxes() {
    final c = context.colors;
    final digits = _code.text;
    return GestureDetector(
      onTap: () => _codeFocus.requestFocus(),
      child: Stack(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 6; i++)
                Container(
                  width: 48,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.scheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: i == digits.length.clamp(0, 5) && _codeFocus.hasFocus ? context.scheme.primary : c.line,
                      width: i == digits.length.clamp(0, 5) && _codeFocus.hasFocus ? 2 : 1.5,
                    ),
                  ),
                  child: Text(i < digits.length ? digits[i] : '', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
            ],
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: TextField(
                controller: _code,
                focusNode: _codeFocus,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                onChanged: (v) {
                  setState(() => _error = null);
                  if (v.length == 6) _checkCode(); // the last digit goes straight to the check
                },
                showCursor: false,
                enableInteractiveSelection: false,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, title, text) = switch (_step) {
      _Step.email => (Icons.lock_outline, 'Reset your password', 'Enter your email and we will send you a 6-digit code to choose a new password.'),
      _Step.code => (Icons.mail_outline, 'Check your email', 'If ${_email.text.trim()} is registered, we sent a 6-digit code to it. It works for 15 minutes.'),
      _Step.password => (Icons.verified_outlined, 'Choose a new password', 'The code is right. Now pick a new password for ${_email.text.trim()}.'),
    };
    return Scaffold(
      appBar: AppBar(leading: BackButton(onPressed: _busy ? null : _back)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              Align(alignment: Alignment.centerLeft, child: IconTile(icon, tone: Tone.success, size: 72)),
              const SizedBox(height: 22),
              Text(title, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(text, style: TextStyle(color: c.muted, fontSize: 16, height: 1.4)),
              const SizedBox(height: 26),
              if (_step == _Step.email)
                AuthField(
                  label: 'Email',
                  controller: _email,
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _sendCode(),
                )
              else if (_step == _Step.code)
                _codeBoxes()
              else ...[
                AuthField(label: 'New password', controller: _password, icon: Icons.lock_outline, password: true, helper: 'At least 8 characters'),
                const SizedBox(height: 14),
                AuthField(label: 'Confirm new password', controller: _confirm, icon: Icons.lock_outline, password: true, hint: 'Repeat the password', onSubmitted: (_) => _reset()),
              ],
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: TextStyle(color: c.danger)),
              ],
              const SizedBox(height: 22),
              FilledButton(
                onPressed: _busy
                    ? null
                    : switch (_step) {
                        _Step.email => _sendCode,
                        _Step.code => _checkCode,
                        _Step.password => _reset,
                      },
                child: _busy
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(switch (_step) {
                        _Step.email => 'Send code',
                        _Step.code => 'Continue',
                        _Step.password => 'Change password',
                      }),
              ),
              if (_step == _Step.code) ...[
                const SizedBox(height: 6),
                TextButton(onPressed: _busy ? null : () => _sendCode(again: true), child: const Text('Send a new code')),
                TextButton(
                  onPressed: _busy ? null : () => setState(() {
                    _step = _Step.email;
                    _error = null;
                  }),
                  child: Text('Use a different email', style: TextStyle(color: c.muted)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
