import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';
import 'package:ecosnap/features/schedule/schedule_screen.dart';
import 'package:ecosnap/shared/utils/format_schedule.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

// One drop-off booking: when and where, the points waiting for it, and reschedule or cancel
class BookingScreen extends StatefulWidget {
  final int bookingId;
  const BookingScreen({super.key, required this.bookingId});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  Map<String, dynamic>? _b;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _api.get('/schedules/mine');
      final all = (data['bookings'] as List).cast<Map<String, dynamic>>();
      final found = all.where((b) => b['id'] == widget.bookingId).firstOrNull;
      if (!mounted) return;
      setState(() {
        _b = found;
        _error = found == null ? 'This booking was not found.' : null;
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

  Future<void> _reschedule() async {
    final b = _b!;
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => ScheduleScreen(submissionId: (b['submissionId'] as num).toInt(), booking: b)));
    if (changed == true) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking updated.')));
      _load();
    }
  }

  Future<void> _cancel() async {
    final ok = await confirmSheet(
      context,
      title: 'Cancel this booking?',
      message: 'Your points stay on hold. You can book another time before the deadline.',
      confirmLabel: 'Cancel booking',
      danger: true,
      icon: Icons.event_busy_outlined,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/schedules/${widget.bookingId}/cancel', {});
      await _load();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = _b;
    return Scaffold(
      appBar: AppBar(title: const Text('My drop-off')),
      body: SafeArea(
        child: _loading
            ? const SkeletonList()
            : b == null
                ? ErrorState(_error ?? 'Something went wrong', onRetry: _load)
                : _content(b, c),
      ),
    );
  }

  Widget _content(Map<String, dynamic> b, AppColors c) {
    final s = context.scheme;
    final status = b['status'] as String;
    final place = (b['location'] as Map).cast<String, dynamic>();
    final points = (b['points'] as num?)?.toInt() ?? 0;
    final (label, tone) = switch (status) {
      'completed' => ('Completed', Tone.success),
      'missed' => ('Missed', Tone.danger),
      'cancelled' => ('Cancelled', Tone.neutral),
      _ => ('Scheduled', Tone.info),
    };
    final scheduled = status == 'scheduled';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const IconTile(Icons.calendar_month_outlined, tone: Tone.success, size: 56),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(longDay(b['date'] as String?), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text('${b['time']} - ${b['endTime']}', style: TextStyle(color: c.muted)),
                            const SizedBox(height: 6),
                            StatusChip(label, tone: tone),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(height: 150, child: PlacesMap(places: [place], selectedId: place['id'] as int?, zoom: 15, interactive: false)),
              ),
              const SizedBox(height: 14),
              Text('${place['name']}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('${place['address']}', style: TextStyle(color: c.muted, fontSize: 13.5)),
              const SizedBox(height: 16),
              if (scheduled)
                _banner(c.warnSoft, c.warn, Icons.schedule, '$points points on hold', 'Released when the branch confirms your drop-off.${b['dropOffBy'] == null ? '' : ' Drop off by ${dayMonth(b['dropOffBy'] as String?)}.'}')
              else if (status == 'completed')
                _banner(c.successSoft, c.success, Icons.check_circle_outline, '+$points points earned', 'The branch confirmed your drop-off.')
              else
                _banner(c.surfaceAlt, c.muted, Icons.info_outline, status == 'missed' ? 'You did not come' : 'Booking cancelled', 'Your points are still on hold. You can book another time from Recent activity before the deadline.'),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => openInMap(place),
                icon: const Icon(Icons.place_outlined, size: 20),
                label: const Text('View in map'),
              ),
            ],
          ),
        ),
        if (scheduled)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (b['canChange'] != true)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text('Changes close 2 hours before the time.', style: TextStyle(color: c.muted, fontSize: 13)),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                  onPressed: _busy || b['canChange'] != true ? null : _reschedule,
                  icon: const Icon(Icons.refresh, size: 20),
                  label: const Text('Reschedule'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: s.primary),
                  onPressed: _busy || b['canChange'] != true ? null : _cancel,
                  child: const Text('Cancel booking'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _banner(Color bg, Color fg, IconData icon, String title, String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: fg, fontSize: 14.5)),
                const SizedBox(height: 2),
                Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: context.scheme.onSurface)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
