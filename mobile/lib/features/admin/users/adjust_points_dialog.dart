import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';

class AdjustPointsDialog extends StatefulWidget {
  final String name;
  final int balance;
  const AdjustPointsDialog({super.key, required this.name, required this.balance});

  @override
  State<AdjustPointsDialog> createState() => _AdjustPointsDialogState();
}

class _AdjustPointsDialogState extends State<AdjustPointsDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'amount': int.parse(_amount.text.trim()),
      'reason': _reason.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adjust points', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${widget.name} has ${formatNumber(widget.balance)} points', style: TextStyle(color: context.colors.muted)),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    helperText: 'Use a minus sign to remove points, for example -50',
                  ),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    if (n == null || n == 0) return 'Enter a whole number, not 0';
                    if (n.abs() > 100000) return 'Too large';
                    if (widget.balance + n < 0) return 'The balance cannot go below 0';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _reason,
                  maxLength: 200,
                  decoration: const InputDecoration(labelText: 'Reason'),
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'Please give a reason' : null,
                ),
                Builder(builder: (context) {
                  final n = int.tryParse(_amount.text.trim());
                  if (n == null || n == 0) return const SizedBox.shrink();
                  final after = widget.balance + n;
                  final bad = after < 0;
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: bad ? context.colors.dangerSoft : context.colors.successSoft, borderRadius: BorderRadius.circular(14)),
                    child: Text('New balance: ${formatNumber(after)} points', style: TextStyle(fontWeight: FontWeight.w800, color: bad ? context.colors.danger : context.colors.success)),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Apply')),
      ],
    );
  }
}