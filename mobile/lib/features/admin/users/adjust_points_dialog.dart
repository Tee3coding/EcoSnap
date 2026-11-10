import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/shared/utils/format.dart';

// Give or take points: amount, reason, and a preview of the new balance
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
      'amount': int.parse(_amount.text.trim().replaceFirst('+', '')),
      'reason': _reason.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = int.tryParse(_amount.text.trim().replaceFirst('+', ''));
    return AdminDialog(
      title: 'Adjust points',
      subtitle: '${widget.name} has ${formatNumber(widget.balance)} points',
      confirmLabel: 'Apply',
      onConfirm: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField(
              'Amount (negative to remove)',
              child: TextFormField(
                controller: _amount,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(signed: true),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: '+25'),
                validator: (v) {
                  final x = int.tryParse((v ?? '').trim().replaceFirst('+', ''));
                  if (x == null || x == 0) return 'Enter a whole number, not 0';
                  if (x.abs() > 100000) return 'Too large';
                  if (widget.balance + x < 0) return 'The balance cannot go below 0';
                  return null;
                },
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Reason (shown to the resident)',
              child: TextFormField(
                controller: _reason,
                maxLength: 200,
                decoration: const InputDecoration(counterText: '', hintText: 'Contest prize'),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Please give a reason' : null,
              ),
            ),
            if (n != null && n != 0) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                decoration: BoxDecoration(color: widget.balance + n < 0 ? c.dangerSoft : c.successSoft, borderRadius: BorderRadius.circular(16)),
                child: Text('New balance: ${formatNumber(widget.balance + n)} points',
                    style: TextStyle(fontWeight: FontWeight.w800, color: widget.balance + n < 0 ? c.danger : c.success)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
