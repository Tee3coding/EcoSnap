import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:ecosnap/core/network/api_client.dart';

// Lets the author change a post's text and add, replace or remove its photo.
// Returns the updated post, or null if cancelled, unchanged or failed (the error is shown).
Future<Map<String, dynamic>?> editPost(BuildContext context, ApiClient api, Map<String, dynamic> post) async {
  final result = await showDialog<_EditResult>(
    context: context,
    builder: (_) => _EditPostDialog(post: post),
  );
  if (result == null || !context.mounted) return null;
  final messenger = ScaffoldMessenger.of(context);
  final path = '/community/posts/${post['id']}';
  try {
    final Map<String, dynamic> res;
    if (result.bytes != null) {
      final ext = result.name.toLowerCase().split('.').last;
      res = await api.uploadFile(path,
          method: 'PATCH',
          field: 'photo',
          bytes: result.bytes!,
          filename: result.name,
          contentType: MediaType('image', ext == 'png' ? 'png' : (ext == 'webp' ? 'webp' : 'jpeg')),
          fields: {'content': result.content});
    } else {
      res = await api.patch(path, {'content': result.content, if (result.removeImage) 'removeImage': true});
    }
    return res['post'] as Map<String, dynamic>;
  } on ApiException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

class _EditResult {
  final String content;
  final bool removeImage;
  final Uint8List? bytes;
  final String name;
  _EditResult(this.content, this.removeImage, this.bytes, this.name);
}

class _EditPostDialog extends StatefulWidget {
  final Map<String, dynamic> post;
  const _EditPostDialog({required this.post});

  @override
  State<_EditPostDialog> createState() => _EditPostDialogState();
}

class _EditPostDialogState extends State<_EditPostDialog> {
  late final TextEditingController _text = TextEditingController(text: (widget.post['content'] as String?) ?? '');
  late final String? _currentUrl = widget.post['imageUrl'] as String?;
  bool _removed = false; // the existing photo is to be removed
  Uint8List? _newBytes;
  String _newName = 'post.jpg';
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _hasImage => _newBytes != null || (_currentUrl != null && !_removed);

  Future<void> _pick() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _newBytes = bytes;
        _newName = file.name.isEmpty ? 'post.jpg' : file.name;
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open the picture.');
    }
  }

  void _removePhoto() {
    setState(() {
      _newBytes = null;
      _removed = _currentUrl != null;
    });
  }

  void _save() {
    final content = _text.text.trim();
    if (content.isEmpty && !_hasImage) {
      setState(() => _error = 'A post needs some text or a photo');
      return;
    }
    Navigator.pop(context, _EditResult(content, _removed && _newBytes == null, _newBytes, _newName));
  }

  Widget _preview() {
    final Widget image;
    if (_newBytes != null) {
      image = Image.memory(_newBytes!, fit: BoxFit.cover);
    } else {
      image = Image.network(_currentUrl!, fit: BoxFit.cover,
          errorBuilder: (context, error, stack) => const Center(child: Icon(Icons.broken_image_outlined)));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(height: 170, width: double.infinity, child: image),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit post', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 2,
                maxLines: 8,
                maxLength: 1000,
                decoration: const InputDecoration(),
              ),
              const SizedBox(height: 8),
              if (_hasImage) _preview(),
              Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _pick,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(_hasImage ? 'Change photo' : 'Add photo'),
                  ),
                  if (_hasImage)
                    const SizedBox(width: 8),
                  if (_hasImage)
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(backgroundColor: context.colors.dangerSoft, foregroundColor: context.colors.danger),
                      onPressed: _removePhoto,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Remove'),
                    ),
                ],
              ),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: TextStyle(color: context.scheme.error))),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
