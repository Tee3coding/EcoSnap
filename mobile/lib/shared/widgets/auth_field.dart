import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';

// A text field with its label above it (green while focused, red when it has an error),
// an optional eye button for passwords, and a grey hint or red error underneath.
class AuthField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final String? hint;
  final String? helper;
  final bool password;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onSubmitted;
  final String? errorText; // an error from the server, shown under the field
  final TextInputAction? textInputAction;
  const AuthField({
    super.key,
    required this.label,
    required this.controller,
    required this.icon,
    this.hint,
    this.helper,
    this.password = false,
    this.keyboardType,
    this.validator,
    this.onSubmitted,
    this.errorText,
    this.textInputAction,
  });

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  final _focus = FocusNode();
  final _key = GlobalKey<FormFieldState<String>>();
  bool _hidden = true;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final failed = (_key.currentState?.hasError ?? false) || widget.errorText != null;
    final color = failed ? c.danger : (_focus.hasFocus ? context.scheme.primary : c.muted);
    OutlineInputBorder red() => OutlineInputBorder(borderRadius: BorderRadius.circular(AppTheme.inputRadius), borderSide: BorderSide(color: c.danger, width: 2));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 6),
          child: Text(widget.label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: color)),
        ),
        TextFormField(
          key: _key,
          controller: widget.controller,
          focusNode: _focus,
          obscureText: widget.password && _hidden,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          onFieldSubmitted: widget.onSubmitted,
          validator: widget.validator,
          decoration: InputDecoration(
            hintText: widget.hint,
            errorStyle: TextStyle(fontSize: 13, color: c.danger),
            prefixIcon: Icon(widget.icon, color: _focus.hasFocus ? context.scheme.primary : c.faint),
            suffixIcon: widget.password
                ? IconButton(
                    icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: c.faint),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  )
                : null,
            enabledBorder: widget.errorText != null ? red() : null,
            focusedBorder: widget.errorText != null ? red() : null,
          ),
        ),
        if (widget.errorText != null)
          Padding(padding: const EdgeInsets.fromLTRB(10, 6, 0, 0), child: Text(widget.errorText!, style: TextStyle(fontSize: 13, color: c.danger)))
        else if (widget.helper != null)
          Padding(padding: const EdgeInsets.fromLTRB(10, 6, 0, 0), child: Text(widget.helper!, style: TextStyle(fontSize: 13, color: c.muted))),
      ],
    );
  }
}
