import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/submission/presentation/submission_result_screen.dart';
import 'package:ecosnap/shared/models/submission_result.dart';

class SubmitScreen extends StatefulWidget {
  const SubmitScreen({super.key});

  @override
  State<SubmitScreen> createState() => _SubmitScreenState();
}

class _SubmitScreenState extends State<SubmitScreen> {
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
    final hasPhoto = _bytes != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan waste')),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: context.colors.infoSoft, borderRadius: BorderRadius.circular(18)),
                  child: Row(
                    children: [
                      Icon(Icons.lightbulb_outline, color: context.colors.info),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                            'One item per photo, in good light, against a plain background. '
                            'Avoid faces and personal information.',
                            style: TextStyle(fontSize: 13)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: hasPhoto
                        ? Image.memory(_bytes!, fit: BoxFit.cover)
                        : Container(
                            color: context.colors.surfaceAlt,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.photo_camera_outlined, size: 56, color: context.colors.faint),
                                const SizedBox(height: 8),
                                Text('Take or choose a photo', style: TextStyle(color: context.colors.muted)),
                              ],
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploading ? null : () => _pick(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(hasPhoto ? 'Retake' : 'Camera'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _uploading ? null : () => _pick(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Gallery'),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  onPressed: (hasPhoto && !_uploading) ? _submit : null,
                  icon: const Icon(Icons.upload_outlined),
                  label: const Text('Send photo'),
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