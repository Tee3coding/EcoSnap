import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Add or edit a drop-off location. The admin searches for the place by name and picks it from the list,
// so there are no coordinates to type. Pops a map ready for the API, or {'delete': true}.
class LocationFormDialog extends StatefulWidget {
  final Map<String, dynamic>? location; // null means "add"
  const LocationFormDialog({super.key, this.location});

  @override
  State<LocationFormDialog> createState() => _LocationFormDialogState();
}

class _LocationFormDialogState extends State<LocationFormDialog> {
  static const _types = ['plastic', 'paper', 'glass', 'metal', 'ewaste', 'organic'];

  final _formKey = GlobalKey<FormState>();
  final _search = TextEditingController();
  late final _name = TextEditingController(text: widget.location?['name'] as String? ?? '');
  late final _hours = TextEditingController(text: widget.location?['hours'] as String? ?? '10:00 - 22:00, every day');
  late final _note = TextEditingController(text: widget.location?['note'] as String? ?? '');
  late final Set<String> _accepts = {...((widget.location?['accepts'] as List?) ?? const []).cast<String>()};
  late bool _visible = widget.location?['isActive'] != false;

  // the chosen place (from the search, or the existing one when editing)
  late String? _address = widget.location?['address'] as String?;
  late String? _area = widget.location?['area'] as String?;
  late double? _lat = (widget.location?['latitude'] as num?)?.toDouble();
  late double? _lng = (widget.location?['longitude'] as num?)?.toDouble();

  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  String? _searchError;
  String? _placeError;
  String? _typeError;
  Timer? _debounce;

  bool get _hasPlace => _lat != null && _lng != null;

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_search, _name, _hours, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    if (text.trim().length < 2) {
      setState(() {
        _results = [];
        _searchError = null;
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 400), () => _runSearch(text.trim()));
  }

  Future<void> _runSearch(String q) async {
    try {
      final data = await context.read<AuthProvider>().api.get('/admin/locations/search?q=${Uri.encodeQueryComponent(q)}');
      if (!mounted || q != _search.text.trim()) return;
      setState(() {
        _results = (data['places'] as List).cast<Map<String, dynamic>>();
        _searchError = _results.isEmpty ? 'No place found. Try the mall name and the city.' : null;
        _searching = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _searchError = e.message;
          _searching = false;
        });
      }
    }
  }

  void _pick(Map<String, dynamic> p) {
    setState(() {
      _lat = (p['latitude'] as num).toDouble();
      _lng = (p['longitude'] as num).toDouble();
      _address = '${p['address']}';
      _area = '${p['area']}'.isEmpty ? (_area ?? '') : '${p['area']}';
      if (_name.text.trim().isEmpty) _name.text = '${p['name']}';
      _results = [];
      _search.clear();
      _placeError = null;
    });
  }

  void _save() {
    final okForm = _formKey.currentState!.validate();
    setState(() {
      _placeError = _hasPlace ? null : 'Search for the place and pick it from the list';
      _typeError = _accepts.isEmpty ? 'Choose at least one item type' : null;
    });
    if (!okForm || !_hasPlace || _accepts.isEmpty) return;
    Navigator.pop(context, {
      'name': _name.text.trim(),
      'address': _address ?? '',
      'area': (_area ?? '').isEmpty ? 'Malaysia' : _area,
      'latitude': _lat,
      'longitude': _lng,
      'hours': _hours.text.trim().isEmpty ? null : _hours.text.trim(),
      'accepts': _types.where(_accepts.contains).toList(),
      'note': _note.text.trim().isEmpty ? null : _note.text.trim(),
      'isActive': _visible,
    });
  }

  Widget _chosenPlace() {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.successSoft, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          const IconTile(Icons.place, tone: Tone.success, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_address ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text('Pinned on the map', style: TextStyle(color: c.muted, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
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
            LabeledField(
              _hasPlace ? 'Find a different place' : 'Find the place',
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                decoration: InputDecoration(
                  hintText: 'Start typing the mall or place name, for example "mid val"',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searching ? const Padding(padding: EdgeInsets.all(14), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
                ),
              ),
            ),
            if (_results.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(18)),
                child: Column(
                  children: [
                    for (final p in _results)
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.place_outlined, color: context.scheme.primary),
                        title: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${p['address']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () => _pick(p),
                      ),
                  ],
                ),
              ),
            if (_searchError != null) Padding(padding: const EdgeInsets.fromLTRB(6, 8, 0, 0), child: Text(_searchError!, style: TextStyle(fontSize: 13, color: c.muted))),
            if (_hasPlace) ...[const SizedBox(height: 12), _chosenPlace()],
            if (_placeError != null) Padding(padding: const EdgeInsets.fromLTRB(6, 8, 0, 0), child: Text(_placeError!, style: TextStyle(fontSize: 13, color: c.danger))),
            const SizedBox(height: 16),
            LabeledField('Name shown to residents', child: TextFormField(controller: _name, validator: (v) => (v == null || v.trim().length < 2) ? 'Enter a name' : null)),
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
