import 'package:flutter/material.dart';
import 'package:ecosnap/core/network/api_client.dart';

// Asks for new text, saves it with PATCH [path] and returns the updated item from the response
// (under [resultKey]), or null if cancelled, unchanged or failed (the error is shown to the user).
Future<Map<String, dynamic>?> editText(
  BuildContext context,
  ApiClient api, {
  required String title,
  required String initial,
  required String path,
  required String resultKey,
  bool allowEmpty = false,
}) async {
  final text = await showDialog<String>(
    context: context,
    builder: (_) => _EditTextDialog(title: title, initial: initial, allowEmpty: allowEmpty),
  );
  if (text == null || text == initial.trim() || !context.mounted) return null;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final res = await api.patch(path, {'content': text});
    return res[resultKey] as Map<String, dynamic>;
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

class _EditTextDialog extends StatefulWidget {
  final String title;
  final String initial;
  final bool allowEmpty;
  const _EditTextDialog({required this.title, required this.initial, required this.allowEmpty});

  @override
  State<_EditTextDialog> createState() => _EditTextDialogState();
}

class _EditTextDialogState extends State<_EditTextDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 8,
          maxLength: 1000,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isEmpty && !widget.allowEmpty) return;
            Navigator.pop(context, text);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
