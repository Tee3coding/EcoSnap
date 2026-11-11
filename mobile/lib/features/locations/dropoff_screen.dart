import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/locations/dropoff_detail_screen.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Drop-off points: a list (nearest first when the phone's location is allowed) or a map with pins
class DropoffScreen extends StatefulWidget {
  const DropoffScreen({super.key});

  @override
  State<DropoffScreen> createState() => _DropoffScreenState();
}

class _DropoffScreenState extends State<DropoffScreen> {
  static const _types = ['plastic', 'paper', 'glass', 'metal', 'ewaste', 'organic'];

  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String? _error;
  bool _mapView = false;
  String _query = '';
  String? _type;
  Map<String, dynamic>? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final here = await currentPosition(); // nearest first; without it the list is A to Z
      if (!mounted) return;
      final q = here == null ? '' : '?lat=${here.latitude}&lng=${here.longitude}';
      final data = await context.read<AuthProvider>().api.get('/locations$q');
      if (!mounted) return;
      setState(() {
        _all = (data['locations'] as List).cast<Map<String, dynamic>>();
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

  List<Map<String, dynamic>> get _shown {
    final q = _query.trim().toLowerCase();
    return [
      for (final p in _all)
        if ((_type == null || acceptedOf(p).contains(_type)) && (q.isEmpty || '${p['name']} ${p['area']} ${p['address']}'.toLowerCase().contains(q))) p,
    ];
  }

  void _open(Map<String, dynamic> p) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DropoffDetailScreen(place: p)));

  Widget _filters() {
    final c = context.colors;
    Widget chip(String? type, String label) {
      final on = _type == type;
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: GestureDetector(
          onTap: () => setState(() => _type = type),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(color: on ? context.scheme.primaryContainer : c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
            child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: on ? context.scheme.primary : c.muted)),
          ),
        ),
      );
    }

    return SizedBox(
      height: 40,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 20), children: [chip(null, 'All'), for (final t in _types) chip(t, prettyCategory(t))]),
    );
  }

  Widget _list(List<Map<String, dynamic>> items) {
    final c = context.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search place or area',
              filled: true,
              fillColor: c.surfaceAlt,
              prefixIcon: Icon(Icons.search, color: c.muted),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(99), borderSide: BorderSide(color: context.scheme.primary, width: 1.5)),
            ),
          ),
        ),
        _filters(),
        const SizedBox(height: 8),
        Expanded(
          child: items.isEmpty
              ? const EmptyState(icon: Icons.place_outlined, title: 'No places found', hint: 'Try another item type or a different search.')
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: items.length,
                    itemBuilder: (_, i) => PlaceCard(place: items[i], onTap: () => _open(items[i])),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _map(List<Map<String, dynamic>> items) {
    final sel = _selected != null && items.any((p) => p['id'] == _selected!['id']) ? _selected! : (items.isEmpty ? null : items.first);
    return Stack(
      children: [
        Positioned.fill(child: PlacesMap(places: items, selectedId: sel?['id'] as int?, onPin: (p) => setState(() => _selected = p))),
        if (sel != null) Positioned(left: 20, right: 20, bottom: 16, child: PlaceCard(place: sel, onTap: () => _open(sel))),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = _shown;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Drop-off points'),
        actions: [
          IconButton(
            tooltip: _mapView ? 'Show list' : 'Show map',
            style: IconButton.styleFrom(backgroundColor: context.scheme.surface, minimumSize: const Size(46, 46)),
            icon: Icon(_mapView ? Icons.format_list_bulleted : Icons.place_outlined),
            onPressed: () => setState(() => _mapView = !_mapView),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _loading
          ? const SkeletonList(rowHeight: 140)
          : _error != null
              ? ErrorState(_error!, onRetry: _load)
              : _mapView
                  ? _map(items)
                  : _list(items),
    );
  }
}
