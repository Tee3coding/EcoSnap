import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// One drop-off point: a small map, hours, accepted items and a Directions button
class DropoffDetailScreen extends StatelessWidget {
  final Map<String, dynamic> place;
  const DropoffDetailScreen({super.key, required this.place});

  Widget _fact(BuildContext context, IconData icon, String label, String value) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.scheme.primary),
          const SizedBox(width: 14),
          SizedBox(width: 104, child: Text(label, style: TextStyle(color: c.muted, fontSize: 13))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final open = place['isOpen'] as bool?;
    final dist = distanceLabel(place['distanceKm'] as num?);
    final accepts = acceptedOf(place).map(prettyCategory).join(', ');
    final note = (place['note'] as String?)?.trim() ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Details')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: SizedBox(height: 190, child: PlacesMap(places: [place], selectedId: place['id'] as int?, zoom: 15, interactive: false)),
                  ),
                  const SizedBox(height: 18),
                  Text('${place['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text('${place['address']}', style: TextStyle(color: c.muted, fontSize: 14)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    if (open != null) StatusChip(open ? 'Open now' : 'Closed now', tone: open ? Tone.success : Tone.neutral),
                    if (dist.isNotEmpty) StatusChip('$dist away', tone: Tone.info),
                  ]),
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
                      child: Column(
                        children: [
                          _fact(context, Icons.schedule, 'Opening hours', ((place['hours'] as String?) ?? '').isEmpty ? 'Not listed' : '${place['hours']}'),
                          _fact(context, Icons.inventory_2_outlined, 'Accepts', accepts.isEmpty ? 'Not listed' : accepts),
                          if (note.isNotEmpty) _fact(context, Icons.info_outline, 'Note', note),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final ok = await openDirections(place);
                  if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Could not open the map.')));
                },
                icon: const Icon(Icons.place_outlined),
                label: const Text('Directions'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
