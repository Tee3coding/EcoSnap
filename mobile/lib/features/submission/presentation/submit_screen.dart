import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/chat_settings.dart';
import 'package:ecosnap/features/submission/presentation/submission_result_screen.dart';
import 'package:ecosnap/shared/models/submission_result.dart';

class SubmitScreen extends StatefulWidget {
  const SubmitScreen({super.key});

  @override
  State<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends State<SubmitScreen> {
  @override
  void initState() {
    super.initState();
    ChatSettings.suppress(); // the assistant button would sit over the camera screen
  }

  @override
  void dispose() {
    ChatSettings.release();
    super.dispose();
  }

  final _picker = ImagePicker();
  XFile? _photo;
  Uint8List? _bytes;
  bool _uploading = false;
  String? _error;

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (file == null) return; // the user cancelled
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = file;
        _bytes = bytes;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}.');
      }
    }
  }

  MediaType _contentType(String name) {
    final ext = name.toLowerCase().split('.').last;
    if (ext == 'png') return MediaType('image', 'png');
    if (ext == 'webp') return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  Future<void> _submit() async {
    if (_photo == null || _bytes == null) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final auth = context.read<AuthProvider>();
    try {
      final name = _photo!.name.isEmpty ? 'photo.jpg' : _photo!.name;
      final data = await auth.api.uploadFile(
        '/submissions',
        field: 'photo',
        bytes: _bytes!,
        filename: name,
        contentType: _contentType(name),
      );
      final result = SubmissionResult.fromJson(data['submission'] as Map<String, dynamic>);
      if (!mounted) return;
      navigator.pushReplacement(
        MaterialPageRoute(builder: (_) => SubmissionResultScreen(result: result)),
      );
    } on ApiException catch (e) {
      if (e.status == 401) {
        // Session expired: sign out and return to the login page
        await auth.logout();
        navigator.popUntil((route) => route.isFirst);
        return;
      }
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasPhoto = _bytes != null;
    Widget soft(IconData icon, String label, VoidCallback? onTap) => Expanded(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: c.surfaceAlt, foregroundColor: context.scheme.onSurface, minimumSize: const Size(64, 50)),
            onPressed: onTap,
            icon: Icon(icon, size: 20),
            label: Text(label),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Scan waste')),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                AspectRatio(
                  aspectRatio: 1.06,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: hasPhoto
                            ? Image.memory(_bytes!, fit: BoxFit.cover)
                            : Container(
                                color: c.surfaceAlt,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.photo_camera_outlined, size: 56, color: c.faint),
                                    const SizedBox(height: 8),
                                    Text('Take or choose a photo', style: TextStyle(color: c.muted)),
                                  ],
                                ),
                              ),
                      ),
                      if (hasPhoto)
                        Positioned(
                          top: 14,
                          right: 14,
                          child: Material(
                            color: context.scheme.surface,
                            shape: const CircleBorder(),
                            elevation: 2,
                            child: IconButton(icon: const Icon(Icons.refresh), tooltip: 'Retake', onPressed: _uploading ? null : () => _pick(ImageSource.camera)),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text('Tip: one clear item, good light, no filters.', style: TextStyle(color: c.muted)),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: c.danger)),
                ],
                const SizedBox(height: 22),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(58), textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  onPressed: (hasPhoto && !_uploading) ? _submit : null,
                  icon: const Icon(Icons.upload_outlined),
                  label: const Text('Send photo'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    soft(Icons.photo_camera_outlined, hasPhoto ? 'Retake' : 'Camera', _uploading ? null : () => _pick(ImageSource.camera)),
                    const SizedBox(width: 12),
                    soft(Icons.photo_library_outlined, 'Gallery', _uploading ? null : () => _pick(ImageSource.gallery)),
                  ],
                ),
              ],
            ),
            if (_uploading)
              Container(
                color: Colors.black54,
                child: const Center(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 16),
                          Text('Checking your photo', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                          SizedBox(height: 4),
                          Text('This usually takes a few seconds'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
