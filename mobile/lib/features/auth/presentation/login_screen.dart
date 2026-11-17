import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/auth/presentation/forgot_password_screen.dart';
import 'package:ecosnap/features/auth/presentation/register_screen.dart';
import 'package:ecosnap/features/auth/presentation/verify_email_screen.dart';
import 'package:ecosnap/shared/widgets/auth_field.dart';
import 'package:ecosnap/shared/widgets/brand.dart';

class LoginScreen extends StatefulWidget {
  // true = administrator-only login (used on the website)
  final bool adminOnly;
  const LoginScreen({super.key, this.adminOnly = false});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().login(_email.text.trim(), _password.text, adminOnly: widget.adminOnly);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (AuthProvider.isNotVerified(e)) {
        // a new code was just emailed; ask for it
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: _email.text.trim())));
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgot() async {
    final email = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => ForgotPasswordScreen(initialEmail: _email.text.trim())));
    if (email != null && mounted) {
      _email.text = email;
      _password.clear();
    }
  }

  Future<void> _register() async {
    // the register page ends with the email confirmation page, which logs the person in
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BrandHeader(
                    title: widget.adminOnly ? 'Admin log in' : 'Welcome back',
                    subtitle: widget.adminOnly ? 'Use your administrator account' : 'Log in to keep recycling and earning',
                  ),
                  // the website's login also takes a branch manager's username
                  AuthField(
                    label: widget.adminOnly ? 'Email or username' : 'Email',
                    controller: _email,
                    icon: widget.adminOnly ? Icons.person_outline : Icons.mail_outline,
                    keyboardType: widget.adminOnly ? TextInputType.text : TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    validator: widget.adminOnly
                        ? (v) => (v == null || v.trim().isEmpty) ? 'Enter your email or username' : null
                        : (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                  ),
                  const SizedBox(height: 14),
                  AuthField(
                    label: 'Password',
                    controller: _password,
                    icon: Icons.lock_outline,
                    password: true,
                    validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                    onSubmitted: (_) => _submit(),
                    errorText: _error,
                  ),
                  // Administrators cannot reset their password here, so the link is for residents only
                  if (!widget.adminOnly)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: _loading ? null : _forgot, child: const Text('Forgot password?', style: TextStyle(fontWeight: FontWeight.w700))),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    onPressed: _loading ? null : _submit,
                    child: _loading ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Text('Log in'),
                  ),
                  // Registration is only for residents, so hide it on the admin site
                  if (!widget.adminOnly) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: Divider(color: c.line)),
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('or', style: TextStyle(color: c.faint))),
                      Expanded(child: Divider(color: c.line)),
                    ]),
                    const SizedBox(height: 14),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(58), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                      onPressed: _register,
                      child: const Text('Create an account'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
