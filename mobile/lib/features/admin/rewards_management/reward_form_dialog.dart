import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/admin/widgets/dashed_box.dart';

// Add or edit a reward: picture on top, then the fields, one Save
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
  Uint8List? _imageBytes;
  String? _imageName;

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

  Widget _uploadArea() {
    final c = context.colors;
    final existing = widget.reward?['imageUrl'] as String?;
    Widget inner;
    if (_imageBytes != null) {
      inner = Image.memory(_imageBytes!, fit: BoxFit.cover, width: double.infinity, height: double.infinity);
    } else if (existing != null) {
      inner = Image.network(existing, fit: BoxFit.cover, width: double.infinity, height: double.infinity, errorBuilder: (_, __, ___) => const SizedBox());
    } else {
      inner = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.upload_outlined, size: 36, color: context.scheme.primary),
          const SizedBox(height: 10),
          const Text('Drop a picture or click to upload', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('JPEG, PNG or WebP, up to 8 MB', style: TextStyle(fontSize: 12.5, color: c.muted)),
        ],
      );
    }
    return InkWell(
      onTap: _pickImage,
      borderRadius: BorderRadius.circular(24),
      child: SizedBox(
        height: 150,
        width: double.infinity,
        child: DashedBox(color: context.scheme.primary, radius: 24, fill: c.surfaceAlt, child: inner),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminDialog(
      title: widget.reward == null ? 'Add reward' : 'Edit reward',
      confirmLabel: 'Save reward',
      onConfirm: _save,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _uploadArea(),
            if (_imageBytes != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() {
                    _imageBytes = null;
                    _imageName = null;
                  }),
                  child: const Text('Remove new picture'),
                ),
              ),
            const SizedBox(height: 18),
            LabeledField(
              'Name',
              child: TextFormField(controller: _name, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null),
            ),
            const SizedBox(height: 14),
            LabeledField('Description (optional)', child: TextFormField(controller: _description, maxLines: 2)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledField(
                    'Point cost',
                    child: TextFormField(
                      controller: _cost,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        return (n == null || n < 1) ? 'Enter 1 or more' : null;
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: LabeledField(
                    'Stock',
                    child: TextFormField(
                      controller: _stock,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        final n = int.tryParse((v ?? '').trim());
                        return n == null ? 'Enter a number' : null;
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
