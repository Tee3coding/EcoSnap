import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Shared pieces of the drop-off points screens (list, map, details)

// The phone's position, or null when location is off or not allowed
Future<Position?> currentPosition() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
    return await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 12)));
  } catch (_) {
    return null;
  }
}

// Opens Google Maps showing the place (a pin on the map, no route)
Future<bool> openInMap(Map<String, dynamic> place) {
  final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${place['latitude']},${place['longitude']}');
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}

String distanceLabel(num? km) {
  if (km == null) return '';
  return km < 1 ? '${(km * 1000).round()} m' : (km < 100 ? '${km.toStringAsFixed(1)} km' : '${formatNumber(km.round())} km');
}

List<String> acceptedOf(Map<String, dynamic> p) => ((p['accepts'] as List?) ?? const []).cast<String>();

// A place as a card: pin tile, name and area, distance, accepted items, opening hours, open or closed
class PlaceCard extends StatelessWidget {
  final Map<String, dynamic> place;
  final VoidCallback? onTap;
  const PlaceCard({super.key, required this.place, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final open = place['isOpen'] as bool?;
    final hours = (place['hours'] as String?) ?? '';
    final dist = distanceLabel(place['distanceKm'] as num?);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const IconTile(Icons.place_outlined, tone: Tone.success, size: 52),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${place['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text('${place['area']}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                      ],
                    ),
                  ),
                  if (dist.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 8), child: StatusChip(dist, tone: Tone.info)),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 6, children: [for (final a in acceptedOf(place)) StatusChip(prettyCategory(a), tone: Tone.neutral)]),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.schedule, size: 18, color: open == true ? c.success : c.faint),
                  const SizedBox(width: 6),
                  Expanded(child: Text(hours.isEmpty ? 'Hours not listed' : hours, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: open == true ? c.success : c.muted))),
                  if (open != null) StatusChip(open ? 'Open' : 'Closed', tone: open ? Tone.success : Tone.neutral),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// An OpenStreetMap map (free, no key) with a pin for every place; the selected pin is red
class PlacesMap extends StatelessWidget {
  final List<Map<String, dynamic>> places;
  final int? selectedId;
  final ValueChanged<Map<String, dynamic>>? onPin;
  final double? zoom;
  final bool interactive;
  final EdgeInsets? fitPadding; // room around the pins when several are shown (the default leaves space for a card)
  const PlacesMap({super.key, required this.places, this.selectedId, this.onPin, this.zoom, this.interactive = true, this.fitPadding});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final points = [for (final p in places) LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble())];
    if (points.isEmpty) return Container(color: c.surfaceAlt, alignment: Alignment.center, child: Text('No places to show', style: TextStyle(color: c.muted)));
    final single = points.length == 1;
    return FlutterMap(
      options: MapOptions(
        initialCenter: points.first,
        initialZoom: zoom ?? 15,
        initialCameraFit: single ? null : CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: fitPadding ?? const EdgeInsets.fromLTRB(48, 80, 48, 200)),
        interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none),
      ),
      children: [
        TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'com.example.ecosnap'),
        MarkerLayer(
          markers: [
            for (var i = 0; i < places.length; i++)
              Marker(
                point: points[i],
                width: 44,
                height: 52,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: onPin == null ? null : () => onPin!(places[i]),
                  child: Icon(Icons.location_on, size: 44, color: places[i]['id'] == selectedId ? c.danger : context.scheme.primary),
                ),
              ),
          ],
        ),
        const RichAttributionWidget(attributions: [TextSourceAttribution('OpenStreetMap contributors')]),
      ],
    );
  }
}
