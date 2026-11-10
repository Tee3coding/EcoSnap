import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _picker = ImagePicker();
  final _text = TextEditingController();
  XFile? _photo;
  Uint8List? _bytes;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = file;
        _bytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}.';
        });
      }
    }
  }

  MediaType _contentType(String name) {
    final ext = name.toLowerCase().split('.').last;
    if (ext == 'png') return MediaType('image', 'png');
    if (ext == 'webp') return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  Future<void> _post() async {
    final text = _text.text.trim();
    if (text.isEmpty && _bytes == null) {
      setState(() {
        _error = 'Write something or add a photo.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final api = context.read<AuthProvider>().api;
    try {
      if (_bytes != null) {
        final name = (_photo?.name ?? '').isEmpty ? 'photo.jpg' : _photo!.name;
        await api.uploadFile(
          '/community/posts',
          field: 'photo',
          bytes: _bytes!,
          filename: name,
          contentType: _contentType(name),
          fields: {'content': text},
        );
      } else {
        await api.post('/community/posts', {'content': text});
      }
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = context.watch<AuthProvider>().user;
    final name = user?.name ?? '';
    Widget tool(IconData icon, String label, VoidCallback? onTap) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: context.scheme.primary, size: 22),
                  const SizedBox(width: 8),
                  Text(label, style: TextStyle(color: context.scheme.primary, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(context).maybePop()),
        centerTitle: true,
        title: const Text('New post', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(84, 42)),
              onPressed: _busy ? null : _post,
              child: const Text('Share'),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  children: [
                    Row(
                      children: [
                        UserAvatar(url: null, name: name, radius: 22),
                        const SizedBox(width: 12),
                        Text(name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _text,
                      minLines: 4,
                      maxLines: 12,
                      maxLength: 1000,
                      enabled: !_busy,
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(fontSize: 18, height: 1.4),
                      decoration: InputDecoration(
                        hintText: 'Share a recycling tip, a result, or a question...',
                        counterText: '',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintStyle: TextStyle(color: c.faint, fontSize: 18),
                      ),
                    ),
                    if (_bytes != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: Image.memory(_bytes!, width: double.infinity, height: 260, fit: BoxFit.cover),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Material(
                                color: Colors.black54,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  icon: const Icon(Icons.close, color: Colors.white),
                                  onPressed: _busy ? null : () => setState(() {
                                    _photo = null;
                                    _bytes = null;
                                  }),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: TextStyle(color: c.danger)),
                    ],
                    const SizedBox(height: 12),
                    Text('Posts are public to other residents. Please avoid faces and personal information.', style: TextStyle(color: c.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Padding(padding: const EdgeInsets.only(right: 24, bottom: 8), child: Text('${_text.text.length} / 1000', style: TextStyle(fontSize: 13, color: c.faint))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Row(
                    children: [
                      tool(Icons.image_outlined, 'Photo', _busy ? null : () => _pick(ImageSource.gallery)),
                      tool(Icons.photo_camera_outlined, 'Camera', _busy ? null : () => _pick(ImageSource.camera)),
                      tool(Icons.tag, 'Hashtag', _busy ? null : () {
                        final t = _text.text;
                        final sep = t.isEmpty || t.endsWith(' ') || t.endsWith('\n') ? '' : ' ';
                        _text.value = TextEditingValue(text: '$t$sep#', selection: TextSelection.collapsed(offset: t.length + sep.length + 1));
                        setState(() {});
                      }),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_busy)
            Container(
              color: Colors.black38,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
