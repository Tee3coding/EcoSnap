import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/widgets/avatar_cropper.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  static const _genders = {
    'male': 'Male',
    'female': 'Female',
    'other': 'Other',
    'prefer_not_to_say': 'Prefer not to say',
  };

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _name = TextEditingController();
  final _bio = TextEditingController();
  final _location = TextEditingController();
  final _age = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _originalEmail = '';
  String? _gender;
  String? _avatarUrl;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    _location.dispose();
    _age.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _fill(Map<String, dynamic> p) {
    _name.text = p['name'] as String? ?? '';
    _bio.text = p['bio'] as String? ?? '';
    _location.text = p['location'] as String? ?? '';
    _age.text = p['age'] == null ? '' : '${p['age']}';
    _email.text = p['email'] as String? ?? '';
    _originalEmail = _email.text;
    _gender = p['gender'] as String?;
    _avatarUrl = p['avatarUrl'] as String?;
  }

  Future<void> _load() async {
    final me = context.read<AuthProvider>().user!.id;
    try {
      final res = await _api.get('/community/users/$me');
      if (!mounted) return;
      setState(() {
        _fill(res['profile'] as Map<String, dynamic>);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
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

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 1024, imageQuality: 85);
      if (file == null) return;
      final picked = await file.readAsBytes();
      if (!mounted) return;
      final cropped = await AvatarCropper.open(context, picked);
      if (cropped == null || !mounted) return; // cancelled
      setState(() {
        _uploading = true;
        _error = null;
      });
      // The cropper returns PNG for PNG sources and JPEG otherwise
      final isPng = cropped.length > 3 && cropped[1] == 0x50 && cropped[2] == 0x4E && cropped[3] == 0x47;
      final name = isPng ? 'avatar.png' : 'avatar.jpg';
      final res = await _api.uploadFile('/me/avatar',
          field: 'photo', bytes: cropped, filename: name, contentType: _contentType(name));
      if (!mounted) return;
      setState(() {
        _avatarUrl = (res['profile'] as Map<String, dynamic>)['avatarUrl'] as String?;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
        });
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      final bio = _bio.text.trim();
      final location = _location.text.trim();
      final ageText = _age.text.trim();
      final newEmail = _email.text.trim().toLowerCase();
      final emailChanged = newEmail != _originalEmail.toLowerCase();
      await _api.patch('/me/profile', {
        'name': _name.text.trim(),
        'bio': bio.isEmpty ? null : bio,
        'location': location.isEmpty ? null : location,
        'gender': _gender,
        'age': ageText.isEmpty ? null : int.parse(ageText),
        if (emailChanged) 'email': newEmail,
        if (emailChanged) 'currentPassword': _password.text,
      });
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
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit profile'),
        actions: [
          TextButton(onPressed: (_saving || _loading) ? null : _save, child: const Text('Save')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            UserAvatar(url: _avatarUrl, name: _name.text, radius: 56),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: context.scheme.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 3),
                                ),
                                child: Icon(Icons.photo_camera, size: 16, color: context.scheme.onPrimary),
                              ),
                            ),
                            if (_uploading) const CircularProgressIndicator(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: _uploading ? null : () => _pickAvatar(ImageSource.camera),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Camera'),
                          ),
                          const SizedBox(width: 10),
                          FilledButton.tonalIcon(
                            onPressed: _uploading ? null : () => _pickAvatar(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('Gallery'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(labelText: 'Name'),
                        validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your name' : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Email (only you can see this)',
                          prefixIcon: Icon(Icons.email_outlined),
                        ),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          return (t.isEmpty || !t.contains('@') || !t.contains('.')) ? 'Enter a valid email' : null;
                        },
                      ),
                      if (_email.text.trim().toLowerCase() != _originalEmail.toLowerCase()) ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Current password (needed to change your email)',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? 'Enter your current password' : null,
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _bio,
                        maxLength: 150,
                        maxLines: 2,
                        decoration: const InputDecoration(
                            labelText: 'Bio (optional)'),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _location,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Location (optional)',
                          prefixIcon: Icon(Icons.location_on_outlined),
                        ),
                      ),
                      const SizedBox(height: 8),
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Gender (only you can see this)',
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String?>(
                            isExpanded: true,
                            value: _gender,
                            items: [
                              const DropdownMenuItem<String?>(value: null, child: Text('Not set')),
                              for (final e in _genders.entries)
                                DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
                            ],
                            onChanged: (v) => setState(() {
                              _gender = v;
                            }),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _age,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Age (only you can see this)',
                        ),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.isEmpty) return null;
                          final n = int.tryParse(t);
                          if (n == null || n < 13 || n > 120) return 'Enter an age from 13 to 120';
                          return null;
                        },
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(_error!, style: const TextStyle(color: Colors.red)),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: (_saving || _uploading) ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Save'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
