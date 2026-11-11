import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/shared/utils/format.dart';

// Add or edit a drop-off location. Pops a map ready for the API, or {'delete': true}.
class LocationFormDialog extends StatefulWidget {
  final Map<String, dynamic>? location; // null means "add"
  const LocationFormDialog({super.key, this.location});

  @override
  State<LocationFormDialog> createState() => _LocationFormDialogState();
}

class _LocationFormDialogState extends State<LocationFormDialog> {
  static const _types = ['plastic', 'paper', 'glass', 'metal', 'ewaste', 'organic'];

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.location?['name'] as String? ?? '');
  late final _address = TextEditingController(text: widget.location?['address'] as String? ?? '');
  late final _area = TextEditingController(text: widget.location?['area'] as String? ?? '');
  late final _lat = TextEditingController(text: widget.location == null ? '' : '${widget.location!['latitude']}');
  late final _lng = TextEditingController(text: widget.location == null ? '' : '${widget.location!['longitude']}');
  late final _hours = TextEditingController(text: widget.location?['hours'] as String? ?? '10:00 - 22:00, every day');
  late final _note = TextEditingController(text: widget.location?['note'] as String? ?? '');
  late final Set<String> _accepts = {...((widget.location?['accepts'] as List?) ?? const []).cast<String>()};
  late bool _visible = widget.location?['isActive'] != false;
  String? _typeError;

  @override
  void dispose() {
    for (final c in [_name, _address, _area, _lat, _lng, _hours, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _coord(String? v, double limit, String what) {
    final n = double.tryParse((v ?? '').trim());
    if (n == null || n.abs() > limit) return 'Enter a $what';
    return null;
  }

  void _save() {
    final okForm = _formKey.currentState!.validate();
    if (_accepts.isEmpty) {
      setState(() => _typeError = 'Choose at least one item type');
      return;
    }
    if (!okForm) return;
    Navigator.pop(context, {
      'name': _name.text.trim(),
      'address': _address.text.trim(),
      'area': _area.text.trim(),
      'latitude': double.parse(_lat.text.trim()),
      'longitude': double.parse(_lng.text.trim()),
      'hours': _hours.text.trim().isEmpty ? null : _hours.text.trim(),
      'accepts': _types.where(_accepts.contains).toList(),
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'isActive': _visible,
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminDialog(
      title: widget.location == null ? 'Add location' : 'Edit location',
      confirmLabel: 'Save location',
      onConfirm: _save,
      width: 580,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabeledField('Name', child: TextFormField(controller: _name, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null)),
            const SizedBox(height: 14),
            LabeledField('Address', child: TextFormField(controller: _address, validator: (v) => (v == null || v.trim().length < 3) ? 'Enter an address' : null)),
            const SizedBox(height: 14),
            LabeledField('Area (city or district)', child: TextFormField(controller: _area, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter the area' : null)),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledField(
                    'Latitude',
                    child: TextFormField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (v) => _coord(v, 90, 'latitude')),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: LabeledField(
                    'Longitude',
                    child: TextFormField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), validator: (v) => _coord(v, 180, 'longitude')),
                  ),
                ),
              ],
            ),
            Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text('Right-click the spot in Google Maps to copy its coordinates', style: TextStyle(fontSize: 12.5, color: c.muted))),
            const SizedBox(height: 14),
            LabeledField('Opening hours', child: TextFormField(controller: _hours)),
            Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text('Write the times as 10:00 - 22:00 so the app can say Open or Closed', style: TextStyle(fontSize: 12.5, color: c.muted))),
            const SizedBox(height: 16),
            Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('Accepts', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted))),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final t in _types)
                  GestureDetector(
                    onTap: () => setState(() {
                      _accepts.contains(t) ? _accepts.remove(t) : _accepts.add(t);
                      _typeError = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(color: _accepts.contains(t) ? context.scheme.primaryContainer : c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                      child: Text(prettyCategory(t), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: _accepts.contains(t) ? context.scheme.primary : c.muted)),
                    ),
                  ),
              ],
            ),
            if (_typeError != null) Padding(padding: const EdgeInsets.fromLTRB(6, 6, 0, 0), child: Text(_typeError!, style: TextStyle(fontSize: 13, color: c.danger))),
            const SizedBox(height: 16),
            LabeledField('Note (optional)', child: TextFormField(controller: _note, maxLength: 255, decoration: const InputDecoration(counterText: ''))),
            const SizedBox(height: 10),
            Row(
              children: [
                const Expanded(child: Text('Show to residents', style: TextStyle(fontWeight: FontWeight.w600))),
                Switch(value: _visible, onChanged: (v) => setState(() => _visible = v)),
              ],
            ),
            if (widget.location != null) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  onPressed: () => Navigator.pop(context, {'delete': true}),
                  icon: const Icon(Icons.delete_outline, size: 20),
                  label: const Text('Delete this location'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
