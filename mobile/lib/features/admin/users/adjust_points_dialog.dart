import 'package:flutter/material.dart';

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
      title: Text('Adjust points: ${widget.name}'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Current balance: ${widget.balance} points'),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(signed: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount',
                    helperText: 'Use a minus sign to remove points, for example -50',
                    border: OutlineInputBorder(),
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
                  decoration: const InputDecoration(labelText: 'Reason', border: OutlineInputBorder()),
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'Please give a reason' : null,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Apply')),
      ],
    );
  }
}