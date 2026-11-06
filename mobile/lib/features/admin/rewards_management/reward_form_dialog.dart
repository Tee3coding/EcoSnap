import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:image_picker/image_picker.dart';

class RewardFormDialog extends StatefulWidget {
  final Map<String, dynamic>? reward; // null means "add"
  const RewardFormDialog({super.key, this.reward});

  @override
  State<RewardFormDialog> createState() => _RewardFormDialogState();
}

class _RewardFormDialogState extends State<RewardFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _cost;
  late final TextEditingController _stock;

  @override
  void initState() {
    super.initState();
    final r = widget.reward;
    _name = TextEditingController(text: r?['name'] as String? ?? '');
    _description = TextEditingController(text: r?['description'] as String? ?? '');
    _cost = TextEditingController(text: r == null ? '' : '${r['pointCost']}');
    _stock = TextEditingController(text: r == null ? '10' : '${r['stockQuantity']}');
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _cost.dispose();
    _stock.dispose();
    super.dispose();
  }

  Uint8List? _imageBytes;
  String? _imageName;

  Future<void> _pickImage() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _imageBytes = bytes;
        _imageName = file.name.isEmpty ? 'reward.jpg' : file.name;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the picture.')));
      }
    }
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    // imageBytes / imageName are for the page to upload; they are not sent to the reward endpoint
    Navigator.pop(context, {
      'name': _name.text.trim(),
      'description': _description.text.trim(),
      'pointCost': int.parse(_cost.text.trim()),
      'stockQuantity': int.parse(_stock.text.trim()),
      if (_imageBytes != null) 'imageBytes': _imageBytes,
      if (_imageBytes != null) 'imageName': _imageName,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.reward == null ? 'Add reward' : 'Edit reward', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: _pickImage,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 150,
                    width: double.infinity,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: context.colors.surfaceAlt,
                      border: Border.all(color: context.scheme.primary, width: 2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: _imageBytes != null
                        ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.upload_outlined, size: 34, color: context.scheme.primary),
                              const SizedBox(height: 8),
                              const Text('Click to add a picture', style: TextStyle(fontWeight: FontWeight.w600)),
                              Text('JPEG, PNG or WebP, up to 8 MB', style: TextStyle(fontSize: 12, color: context.colors.muted)),
                            ],
                          ),
                  ),
                ),
                if (_imageBytes != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        _imageBytes = null;
                        _imageName = null;
                      }),
                      child: const Text('Remove picture'),
                    ),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                      labelText: 'Description (optional)'),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                  controller: _cost,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Point cost'),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return (n == null || n < 1) ? 'Enter 1 or more' : null;
                  },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                  controller: _stock,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Stock'),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return n == null ? 'Enter a number (0 or more)' : null;
                  },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save reward')),
      ],
    );
  }
}