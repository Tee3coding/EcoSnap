import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';
import 'package:ecosnap/features/schedule/booking_screen.dart';
import 'package:ecosnap/shared/utils/format_schedule.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// Book a drop-off: choose the branch (on the map or from the list), a day and a time.
// With `booking` set it changes that booking instead of making a new one.
class ScheduleScreen extends StatefulWidget {
  final int submissionId;
  final Map<String, dynamic>? booking;
  const ScheduleScreen({super.key, required this.submissionId, this.booking});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const _daysAhead = 14;

  List<Map<String, dynamic>> _places = [];
  Map<String, dynamic>? _place;
  late final List<DateTime> _days;
  late DateTime _day;
  String? _time;
  List<Map<String, dynamic>> _slots = [];
  bool _loading = true;
  bool _slotsLoading = false;
  bool _saving = false;
  String? _error;
  String? _slotsError;

  bool get _changing => widget.booking != null;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _days = [for (var i = 0; i <= _daysAhead; i++) DateTime(today.year, today.month, today.day + i)];
    _day = _days.first;
    _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final here = await currentPosition();
      if (!mounted) return;
      final q = here == null ? '' : '?lat=${here.latitude}&lng=${here.longitude}';
      final data = await _api.get('/locations$q');
      if (!mounted) return;
      final places = (data['locations'] as List).cast<Map<String, dynamic>>();
      final current = widget.booking?['location']?['id'];
      setState(() {
        _places = places;
        _place = places.where((p) => p['id'] == current).firstOrNull ?? places.firstOrNull;
        _loading = false;
      });
      if (_place != null) _loadSlots();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadSlots() async {
    final place = _place;
    if (place == null) return;
    setState(() {
      _slotsLoading = true;
      _slotsError = null;
    });
    final day = ymd(_day);
    try {
      final data = await _api.get('/schedules/slots?locationId=${place['id']}&date=$day');
      if (!mounted || day != ymd(_day) || place != _place) return;
      final slots = (data['slots'] as List).cast<Map<String, dynamic>>();
      setState(() {
        _slots = slots;
        if (_time != null && !slots.any((s) => s['time'] == _time && s['available'] == true)) _time = null;
        _slotsLoading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _slotsError = e.message;
          _slotsLoading = false;
        });
      }
    }
  }

  void _choose(Map<String, dynamic> place) {
    if (place == _place) return;
    setState(() {
      _place = place;
      _time = null;
    });
    _loadSlots();
  }

  Future<void> _pickPlace() async {
    final c = context.colors;
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            const Padding(padding: EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text('Choose a branch', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
            for (final p in _places)
              ListTile(
                leading: const IconTile(Icons.place_outlined, tone: Tone.success, size: 44),
                title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text([distanceLabel(p['distanceKm'] as num?), '${p['hours'] ?? ''}'].where((s) => s.isNotEmpty).join('  -  '), style: TextStyle(color: c.muted)),
                trailing: p['id'] == _place?['id'] ? Icon(Icons.check_circle, color: context.scheme.primary) : null,
                onTap: () => Navigator.pop(ctx, p),
              ),
          ],
        ),
      ),
    );
    if (picked != null) _choose(picked);
  }

  Future<void> _confirm() async {
    final place = _place;
    if (place == null || _time == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final body = {'locationId': place['id'], 'date': ymd(_day), 'time': _time};
    try {
      if (_changing) {
        await _api.patch('/schedules/${widget.booking!['id']}', body);
        navigator.pop(true);
      } else {
        final res = await _api.post('/schedules', {'submissionId': widget.submissionId, ...body});
        final id = (res['booking']['id'] as num).toInt();
        navigator.pushReplacement(MaterialPageRoute(builder: (_) => BookingScreen(bookingId: id)));
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.message);
        _loadSlots(); // the slot may have just been taken
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _placeCard() {
    final c = context.colors;
    final p = _place!;
    final dist = distanceLabel(p['distanceKm'] as num?);
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: _pickPlace,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const IconTile(Icons.place_outlined, tone: Tone.success, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    Text([if (dist.isNotEmpty) dist, '${p['hours'] ?? 'Hours not listed'}'].join('  -  '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: c.muted)),
                  ],
                ),
              ),
              const StatusChip('Change', tone: Tone.neutral),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dayStrip() {
    final c = context.colors;
    final s = context.scheme;
    return SizedBox(
      height: 76,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final d = _days[i];
          final on = ymd(d) == ymd(_day);
          return GestureDetector(
            onTap: () {
              setState(() {
                _day = d;
                _time = null;
              });
              _loadSlots();
            },
            child: Container(
              width: 64,
              decoration: BoxDecoration(
                color: on ? s.primary : s.surface,
                borderRadius: BorderRadius.circular(18),
                border: on ? null : Border.all(color: c.line),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(i == 0 ? 'Today' : weekdayOf(d), style: TextStyle(fontSize: 12, color: on ? s.onPrimary : c.muted)),
                  const SizedBox(height: 4),
                  Text('${d.day}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: on ? s.onPrimary : s.onSurface)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _slotGrid() {
    final c = context.colors;
    final s = context.scheme;
    if (_slotsLoading && _slots.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    if (_slotsError != null) return Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(_slotsError!, style: TextStyle(color: c.danger)));
    final open = _slots.where((x) => x['available'] == true).length;
    if (_slots.isEmpty || open == 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(_slots.isEmpty ? 'No times on this day.' : 'No times left on this day. Try another day.', style: TextStyle(color: c.muted)),
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 2 * 8) / 3;
      return Opacity(
        opacity: _slotsLoading ? 0.5 : 1,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final slot in _slots)
              Builder(builder: (_) {
                final on = slot['time'] == _time;
                final available = slot['available'] == true;
                final full = slot['full'] == true;
                return GestureDetector(
                  onTap: available ? () => setState(() => _time = slot['time'] as String) : null,
                  child: Container(
                    width: w,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? s.primary : s.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: on ? null : Border.all(color: c.line, width: 1.5),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${slot['time']}', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: on ? s.onPrimary : (available ? s.onSurface : c.faint))),
                        if (full) Text('Full', style: TextStyle(fontSize: 9.5, color: c.faint)),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    return Scaffold(
      appBar: AppBar(title: Text(_changing ? 'Change booking' : 'Schedule drop-off')),
      body: SafeArea(
        child: _loading
            ? const SkeletonList()
            : _place == null
                ? ErrorState(_error ?? 'There are no drop-off locations to book yet.', onRetry: _load)
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: SizedBox(
                                height: 150,
                                // only the chosen branch: the places are spread over the whole country, so "Change" lists the others
                                child: PlacesMap(places: [_place!], selectedId: _place!['id'] as int?, interactive: false, zoom: 15),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _placeCard(),
                            const SizedBox(height: 20),
                            const Text('Day', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            const SizedBox(height: 10),
                            _dayStrip(),
                            const SizedBox(height: 20),
                            const Text('Time', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                            const SizedBox(height: 10),
                            _slotGrid(),
                            if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: c.danger))),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_time != null)
                              Container(
                                width: double.infinity,
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(color: s.primaryContainer, borderRadius: BorderRadius.circular(18)),
                                child: Row(
                                  children: [
                                    Icon(Icons.calendar_month_outlined, color: s.primary),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(slotLabel(ymd(_day), _time), style: const TextStyle(fontWeight: FontWeight.w800)),
                                          Text('${_place!['name']}', style: TextStyle(fontSize: 12.5, color: c.muted)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                              onPressed: _time == null || _saving ? null : _confirm,
                              child: _saving
                                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                                  : Text(_changing ? 'Save new time' : 'Confirm booking'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}
