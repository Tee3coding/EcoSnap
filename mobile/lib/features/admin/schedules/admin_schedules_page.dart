import 'package:flutter/material.dart';
import 'package:ecosnap/features/admin/export/export_card.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/admin/widgets/grid_rows.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/utils/format_schedule.dart';
import 'package:ecosnap/shared/widgets/app_dropdown.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';

class AdminSchedulesPage extends StatefulWidget {
  const AdminSchedulesPage({super.key});

  @override
  State<AdminSchedulesPage> createState() => _AdminSchedulesPageState();
}

class _AdminSchedulesPageState extends State<AdminSchedulesPage> {
  late Future<Map<String, dynamic>> _future;
  List<Map<String, dynamic>> _branches = [];
  String _status = 'upcoming';
  int? _branch;
  String _query = '';
  bool _busy = false;

  bool get _manager => context.read<AuthProvider>().user?.isBranchManager == true;

  @override
  void initState() {
    super.initState();
    _future = _load();
    _loadBranches();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/schedules?status=$_status${_branch == null ? '' : '&locationId=$_branch'}');
  void _reload() => setState(() { _future = _load(); });

  Future<void> _loadBranches() async {
    if (_manager || context.read<AuthProvider>().user?.can('locations') != true) return;
    try {
      final data = await _api.get('/admin/locations');
      if (mounted) setState(() => _branches = (data['locations'] as List).cast<Map<String, dynamic>>());
    } on ApiException {
    }
  }

  Future<void> _open(Map<String, dynamic> b) async {
    final result = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _BookingDialog(booking: b));
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (result['action'] == 'complete') {
        final res = await _api.post('/admin/schedules/${b['id']}/complete', {
          if (result['points'] != null) 'points': result['points'],
          if (result['reason'] != null) 'reason': result['reason'],
        });
        messenger.showSnackBar(SnackBar(content: Text('Drop-off completed. ${res['points']} points given to ${b['resident']['name']}.')));
        _status = 'completed';
      } else if (result['action'] == 'reject') {
        await _api.post('/admin/schedules/${b['id']}/reject', {'reason': result['reason']});
        messenger.showSnackBar(SnackBar(content: Text('Item rejected. No points were given to ${b['resident']['name']}.')));
        _status = 'cancelled';
      } else {
        await _api.post('/admin/schedules/${b['id']}/miss', {});
        messenger.showSnackBar(const SnackBar(content: Text('Marked as missed.')));
        _status = 'missed';
      }
      if (mounted) _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _stat(IconData icon, String label, int value, Tone tone) {
    final c = context.colors;
    final (bg, fg) = toneColors(context, tone);
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Row(
        children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: fg, size: 24)),
          const SizedBox(width: 14),
          Expanded(child: Text(label, style: TextStyle(color: c.muted, fontSize: 13.5))),
          Text('$value', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _branchFilter() {
    return SizedBox(
      width: 260,
      child: AppDropdown<int>(
        value: _branch,
        icon: Icons.place_outlined,
        items: [(null, 'All branches'), for (final b in _branches) ((b['id'] as num).toInt(), '${b['name']}')],
        onChanged: (v) {
          _branch = v;
          _reload();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = context.watch<AuthProvider>().user!;
    final manager = user.isBranchManager;
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      searchHint: 'Search resident',
      actions: [
        if (ExportButton.allowed(context)) ExportButton(kind: 'schedules', filters: {'status': _status, 'locationId': _branch?.toString() ?? '', 'search': _query}),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          if (manager)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(color: context.scheme.primaryContainer, borderRadius: BorderRadius.circular(18)),
              child: Row(
                children: [
                  Icon(Icons.place_outlined, color: context.scheme.primary),
                  const SizedBox(width: 12),
                  Flexible(child: Text(user.branchName ?? 'No branch assigned', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: context.scheme.primary))),
                  const SizedBox(width: 14),
                  Flexible(child: Text(user.branchName == null ? 'Ask a super administrator to assign your branch' : 'You only see the bookings for your own branch', style: TextStyle(color: c.muted, fontSize: 13.5))),
                ],
              ),
            ),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              final counts = (snap.data?['counts'] as Map?)?.cast<String, dynamic>() ?? const {};
              int n(String k) => (counts[k] as num?)?.toInt() ?? 0;
              final all = (snap.data?['items'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
              final items = [
                for (final b in all)
                  if (_query.isEmpty || '${b['resident']['name']} ${b['resident']['email']} ${b['item']['description'] ?? ''}'.toLowerCase().contains(_query)) b,
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(builder: (context, box) {
                    return EqualGrid(
                      columns: box.maxWidth >= 900 ? 4 : 2,
                      children: [
                        _stat(Icons.calendar_today_outlined, 'Today', n('today'), Tone.info),
                        _stat(Icons.schedule, 'Upcoming', n('upcoming'), Tone.warn),
                        _stat(Icons.check_rounded, 'Completed', n('completed'), Tone.success),
                        _stat(Icons.close_rounded, 'Missed', n('missed'), Tone.danger),
                      ],
                    );
                  }),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 16,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PillTabs<String>(
                        items: const [('upcoming', 'Upcoming'), ('today', 'Today'), ('completed', 'Completed'), ('missed', 'Missed'), ('cancelled', 'Cancelled')],
                        value: _status,
                        onChanged: (v) {
                          _status = v;
                          _reload();
                        },
                      ),
                      if (!manager && _branches.isNotEmpty) _branchFilter(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (snap.connectionState != ConnectionState.done)
                    const Padding(padding: EdgeInsets.all(56), child: Center(child: CircularProgressIndicator()))
                  else if (snap.hasError)
                    ErrorState('${snap.error}', onRetry: _reload)
                  else if (all.isEmpty)
                    const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.calendar_month_outlined, title: 'No bookings here', hint: 'Bookings appear when residents schedule a drop-off.'))
                  else if (items.isEmpty)
                    const Padding(padding: EdgeInsets.all(40), child: EmptyState(icon: Icons.search_off, title: 'Nothing matches'))
                  else
                    AdminTable(
                      headers: ['PHOTO', if (!manager) ...['RESIDENT', 'BRANCH'] else 'RESIDENT', 'DATE AND TIME', 'ITEM', 'STATUS'],
                      flex: [2, if (!manager) ...[4, 3] else 4, 3, 3, 2],
                      minWidth: manager ? 960 : 1140,
                      onTap: [for (final b in items) _busy ? null : () => _open(b)],
                      rows: [
                        for (final b in items)
                          [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Container(color: c.surfaceAlt, child: AuthImage(key: ValueKey('booking-thumb-${b['id']}'), path: '/admin/schedules/${b['id']}/image', width: 84, height: 60, fit: BoxFit.cover)),
                              ),
                            ),
                            NameCell(name: '${b['resident']['name']}', email: '${b['resident']['email']}'),
                            if (!manager) Text('${b['location']['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 15)),
                            Text(slotLabel(b['date'] as String?, b['time'] as String?), style: TextStyle(color: c.muted, fontSize: 15)),
                            Text(_itemText(b), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c.muted, fontSize: 15)),
                            _statusChip(b['status'] as String),
                          ],
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

String _itemText(Map<String, dynamic> b) {
  final item = (b['item'] as Map).cast<String, dynamic>();
  final qty = item['quantity'] ?? 1;
  return '${prettyCategory(item['category'] as String?)} x$qty  -  ${b['points']} pts';
}

Widget _statusChip(String status) => switch (status) {
      'completed' => const StatusChip('Completed', tone: Tone.success),
      'missed' => const StatusChip('Missed', tone: Tone.danger),
      'cancelled' => const StatusChip('Cancelled', tone: Tone.neutral),
      _ => const StatusChip('Scheduled', tone: Tone.info),
    };

class _BookingDialog extends StatefulWidget {
  final Map<String, dynamic> booking;
  const _BookingDialog({required this.booking});

  @override
  State<_BookingDialog> createState() => _BookingDialogState();
}

class _BookingDialogState extends State<_BookingDialog> {
  final _formKey = GlobalKey<FormState>();
  late final int _held = (widget.booking['points'] as num?)?.toInt() ?? 0;
  late final TextEditingController _points = TextEditingController(text: '$_held');
  final _reason = TextEditingController();

  @override
  void dispose() {
    _points.dispose();
    _reason.dispose();
    super.dispose();
  }

  int? get _typed => int.tryParse(_points.text.trim());
  bool get _changed => _typed != null && _typed != _held;

  Widget _row(BuildContext context, IconData icon, String label, String value) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.scheme.primary),
          const SizedBox(width: 14),
          SizedBox(width: 120, child: Text(label, style: TextStyle(color: c.muted, fontSize: 13.5))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5))),
        ],
      ),
    );
  }

  void _complete() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, {
      'action': 'complete',
      if (_changed) ...{'points': _typed, 'reason': _reason.text.trim()},
    });
  }

  Future<void> _reject() async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _RejectReasonDialog());
    if (reason != null && mounted) Navigator.pop(context, {'action': 'reject', 'reason': reason});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final b = widget.booking;
    final scheduled = b['status'] == 'scheduled';
    final resident = (b['resident'] as Map).cast<String, dynamic>();
    final item = (b['item'] as Map).cast<String, dynamic>();
    return AdminDialog(
      title: 'Drop-off booking',
      subtitle: '${resident['name']}  -  ${resident['email']}',
      cancelLabel: 'Close',
      confirmLabel: 'Complete',
      onConfirm: scheduled ? _complete : null,
      width: 540,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(color: c.surfaceAlt, child: AuthImage(key: ValueKey('booking-photo-${b['id']}'), path: '/admin/schedules/${b['id']}/image', height: 240)),
            ),
            const SizedBox(height: 14),
            Align(alignment: Alignment.centerLeft, child: _statusChip(b['status'] as String)),
            const SizedBox(height: 6),
            _row(context, Icons.inventory_2_outlined, 'Item', '${prettyCategory(item['category'] as String?)} x${item['quantity'] ?? 1}${(item['description'] ?? '').toString().isEmpty ? '' : '  -  ${item['description']}'}'),
            Divider(height: 1, color: c.line),
            _row(context, Icons.calendar_month_outlined, 'When', '${longDay(b['date'] as String?)}, ${b['time']} - ${b['endTime']}'),
            Divider(height: 1, color: c.line),
            _row(context, Icons.place_outlined, 'Branch', '${b['location']['name']}'),
            Divider(height: 1, color: c.line),
            _row(context, Icons.schedule, 'Drop off by', longDay(b['dropOffBy'] as String?)),
            if (!scheduled) ...[
              Divider(height: 1, color: c.line),
              _row(context, Icons.star_outline, b['status'] == 'completed' ? 'Points given' : 'Points on hold', '${b['points']} points'),
            ],
            if (scheduled) ...[
              const SizedBox(height: 16),
              LabeledField(
                'Points to give',
                child: TextFormField(
                  controller: _points,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.star_outline)),
                  validator: (v) {
                    final n = int.tryParse((v ?? '').trim());
                    return n == null || n < 1 || n > 10000 ? 'Enter 1 to 10000' : null;
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 0, 0),
                child: Text('The AI estimated $_held points. Change the number if the items you checked were different.', style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.35)),
              ),
              if (_changed) ...[
                const SizedBox(height: 14),
                LabeledField(
                  'Reason for changing the points',
                  child: TextFormField(
                    controller: _reason,
                    maxLength: 200,
                    decoration: const InputDecoration(counterText: ''),
                    validator: (v) => _changed && (v ?? '').trim().length < 3 ? 'Please give a short reason' : null,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.warnSoft, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: c.warn, size: 22),
                    const SizedBox(width: 12),
                    Expanded(child: Text('Complete the booking only after you have checked the items. ${resident['name']} receives the points straight away.', style: const TextStyle(height: 1.4, fontSize: 13.5))),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                    onPressed: () => Navigator.pop(context, {'action': 'miss'}),
                    icon: const Icon(Icons.event_busy_outlined, size: 20),
                    label: const Text('Mark as missed'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: c.danger),
                    onPressed: _reject,
                    icon: const Icon(Icons.block, size: 20),
                    label: const Text('Reject item'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject this item?'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Use this when the item brought to the branch is not what the photo showed, or cannot be recycled. The held points are removed and the booking is closed.', style: TextStyle(height: 1.4)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _reason,
              autofocus: true,
              maxLength: 255,
              decoration: const InputDecoration(labelText: 'Reason shown to the resident'),
              validator: (v) => (v ?? '').trim().length < 3 ? 'Please give a short reason' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) Navigator.pop(context, _reason.text.trim());
          },
          child: const Text('Reject item'),
        ),
      ],
    );
  }
}
