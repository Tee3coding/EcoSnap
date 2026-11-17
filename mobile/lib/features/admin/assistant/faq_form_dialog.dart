import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';

// Add or edit one FAQ answer for the recycling assistant. Pops a map ready for the API, or {'delete': true}.
class FaqFormDialog extends StatefulWidget {
  final Map<String, dynamic>? faq; // null means "add"
  const FaqFormDialog({super.key, this.faq});

  @override
  State<FaqFormDialog> createState() => _FaqFormDialogState();
}

class _FaqFormDialogState extends State<FaqFormDialog> {
  static const _maxKeywords = 12;

  final _formKey = GlobalKey<FormState>();
  late final _question = TextEditingController(text: widget.faq?['question'] as String? ?? '');
  late final _answer = TextEditingController(text: widget.faq?['answer'] as String? ?? '');
  final _keyword = TextEditingController();
  late final List<String> _keywords = [...((widget.faq?['keywords'] as List?) ?? const []).cast<String>()];
  late bool _visible = widget.faq?['isActive'] != false;
  String? _keywordError;

  @override
  void dispose() {
    _question.dispose();
    _answer.dispose();
    _keyword.dispose();
    super.dispose();
  }

  // Adds what is typed as a keyword (lower case, no repeats). A comma adds several at once.
  void _addKeyword() {
    final words = _keyword.text.split(',').map((w) => w.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase()).where((w) => w.isNotEmpty);
    setState(() {
      _keywordError = null;
      for (final w in words) {
        final word = w.length > 30 ? w.substring(0, 30) : w;
        if (_keywords.contains(word)) continue;
        if (_keywords.length >= _maxKeywords) {
          _keywordError = 'At most $_maxKeywords keywords';
          break;
        }
        _keywords.add(word);
      }
      _keyword.clear();
    });
  }

  void _save() {
    if (_keyword.text.trim().isNotEmpty) _addKeyword(); // a word still being typed counts
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'question': _question.text.trim(),
      'answer': _answer.text.trim(),
      'keywords': _keywords,
      'isActive': _visible,
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    return AdminDialog(
      title: widget.faq == null ? 'Add FAQ' : 'Edit FAQ',
      subtitle: 'The assistant uses this answer when a question matches',
      confirmLabel: 'Save',
      onConfirm: _save,
      width: 580,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField(
              'Question',
              child: TextFormField(
                controller: _question,
                maxLength: 200,
                decoration: const InputDecoration(counterText: ''),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Enter the question' : null,
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Answer',
              child: TextFormField(
                controller: _answer,
                maxLength: 1000,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(counterText: ''),
                validator: (v) => (v == null || v.trim().length < 3) ? 'Enter the answer' : null,
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              'Keywords',
              child: TextField(
                controller: _keyword,
                onSubmitted: (_) => _addKeyword(),
                decoration: InputDecoration(
                  hintText: 'Type a word and press Enter',
                  suffixIcon: IconButton(icon: const Icon(Icons.add), tooltip: 'Add keyword', onPressed: _addKeyword),
                ),
              ),
            ),
            if (_keywords.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final k in _keywords)
                      InputChip(
                        label: Text(k, style: TextStyle(fontWeight: FontWeight.w700, color: s.primary)),
                        backgroundColor: s.primaryContainer,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        deleteIconColor: s.primary,
                        onDeleted: () => setState(() => _keywords.remove(k)),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 0, 0),
              child: Text(_keywordError ?? 'Add the same word in each language people use (English, Malay, Chinese).', style: TextStyle(fontSize: 12.5, color: _keywordError == null ? c.muted : c.danger)),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(18)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: c.info, size: 22),
                  const SizedBox(width: 12),
                  const Expanded(child: Text('The assistant also uses the most relevant FAQ answers when it replies, and shows one directly if Gemini is busy.', style: TextStyle(height: 1.4, fontSize: 13.5))),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(child: Text('Visible to the assistant', style: TextStyle(fontWeight: FontWeight.w600))),
                Switch(value: _visible, onChanged: (v) => setState(() => _visible = v)),
              ],
            ),
            if (widget.faq != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  onPressed: () => Navigator.pop(context, {'delete': true}),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text('Delete this FAQ'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
