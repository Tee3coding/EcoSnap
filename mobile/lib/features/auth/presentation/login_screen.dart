import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/auth/presentation/forgot_password_screen.dart';
import 'package:ecosnap/features/auth/presentation/register_screen.dart';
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
      await context.read<AuthProvider>().login(
            _email.text.trim(),
            _password.text,
            adminOnly: widget.adminOnly,
          );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
                    validator: (v) =>
                        (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Enter your password' : null,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Log in'),
                  ),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () async {
                            final email = await Navigator.of(context).push<String>(MaterialPageRoute(
                                builder: (_) => ForgotPasswordScreen(initialEmail: _email.text.trim())));
                            if (email != null && mounted) {
                              _email.text = email;
                              _password.clear();
                            }
                          },
                    child: const Text('Forgot password?'),
                  ),
                  // Registration is only for residents, so hide it on the admin site
                if (!widget.adminOnly)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    onPressed: () async {
                      final email = await Navigator.of(context).push<String>(
                        MaterialPageRoute(builder: (_) => const RegisterScreen()));
                        if (email != null && mounted) {
                        _email.text = email;
                        _password.clear();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Account created. Please log in.')),
                        );
                      }
                    },
                    child: const Text('Create an account'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}