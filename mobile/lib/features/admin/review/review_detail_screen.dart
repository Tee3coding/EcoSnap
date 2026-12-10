import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/app_dropdown.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

class ReviewDetailScreen extends StatefulWidget {
  final int submissionId;
  const ReviewDetailScreen({super.key, required this.submissionId});

  @override
  State<ReviewDetailScreen> createState() => _ReviewDetailScreenState();
}

class _ReviewDetailScreenState extends State<ReviewDetailScreen> {
  Map<String, dynamic>? _s;
  List<Map<String, dynamic>> _categories = [];
  String? _category;
  int _quantity = 1;
  bool _manual = false;
  final _points = TextEditingController();
  final _reason = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _points.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _api.get('/admin/categories'),
        _api.get('/admin/submissions/${widget.submissionId}'),
      ]);
      final cats = (results[0]['categories'] as List).cast<Map<String, dynamic>>();
      final s = results[1]['submission'] as Map<String, dynamic>;
      final suggestion = (s['finalCategory'] ?? s['aiCategory']) as String?;
      final awardable = cats.where((c) => (c['pointsPerUnit'] as num) > 0).map((c) => c['name'] as String);
      if (!mounted) return;
      setState(() {
        _categories = cats;
        _s = s;
        _category = awardable.contains(suggestion) ? suggestion : null;
        _quantity = (s['quantity'] as num).toInt();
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

  bool get _pending => _s?['canReview'] == true;
  bool get _autoRejected => _s?['autoRejected'] == true;
  bool get _canApprove => _pending || _autoRejected;

  int get _perUnit {
    final c = _categories.firstWhere((c) => c['name'] == _category, orElse: () => <String, dynamic>{'pointsPerUnit': 0});
    return (c['pointsPerUnit'] as num).toInt();
  }

  int get _formula => _perUnit * _quantity;
  int? get _finalPoints => _manual ? int.tryParse(_points.text.trim()) : _formula;

  Future<void> _fail(ApiException e) async {
    if (e.status == 401) {
      await context.read<AuthProvider>().logout();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      return;
    }
    if (mounted) setState(() => _error = e.message);
  }

  Future<void> _approve({bool hold = false}) async {
    final value = _finalPoints;
    if (_category == null) return;
    if (value == null || value < 1 || value > 10000) {
      setState(() => _error = 'Enter points from 1 to 10000.');
      return;
    }
    final adjusted = _manual && value != _formula;
    final reason = _reason.text.trim();
    if (adjusted && reason.length < 3) {
      setState(() => _error = 'Please give a reason for changing the points.');
      return;
    }

    final name = _s!['userName'];
    final ok = await askConfirm(
      context,
      title: hold ? 'Approve and wait for drop-off' : 'Confirm item received',
      subtitle: hold ? '$value points will be held for $name' : '$name will receive $value points',
      message: (hold
              ? '$name can now book a drop-off for $_quantity x ${prettyCategory(_category)}. The points are given when the branch confirms the item.'
              : 'Confirm that you received this item: $_quantity x ${prettyCategory(_category)}.') +
          '${adjusted ? '\n\nThe formula would give $_formula points. Reason for the change: $reason' : ''}'
          '${_autoRejected ? '\n\nThis photo was rejected automatically. Approving it overrides that decision.' : ''}',
      confirmLabel: 'Confirm',
    );
    if (!ok || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await _api.post('/admin/submissions/${widget.submissionId}/approve', {
        'category': _category,
        'quantity': _quantity,
        if (adjusted) 'points': value,
        if (adjusted) 'pointsReason': reason,
        'mode': hold ? 'hold' : 'now',
      });
      final sub = data['submission'];
      messenger.showSnackBar(SnackBar(
          content: Text(hold
              ? 'Approved. ${sub['pointsHeld']} points held until $name drops the item off.'
              : 'Approved. ${sub['pointsAwarded']} points given to $name.')));
      navigator.pop(true);
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final reason = await askReason(
      context,
      title: 'Reject submission',
      subtitle: '${_s!['userName']} will see this reason',
      confirmLabel: 'Reject',
      quick: const ['Blurry photo', 'Not recyclable', 'Duplicate'],
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _api.post('/admin/submissions/${widget.submissionId}/reject', {'reason': reason});
      messenger.showSnackBar(const SnackBar(content: Text('Photo rejected.')));
      navigator.pop(true);
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _fact(String label, String value, {bool last = false}) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 13),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: c.line))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: c.muted, fontSize: 14.5)),
          const SizedBox(width: 16),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return AdminPage(
      title: 'Submission #${widget.submissionId}',
      subtitle: s == null ? null : (_autoRejected ? 'Rejected automatically' : statusLabel('${s['status']}')),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? ErrorState(_error ?? 'Could not load this submission', onRetry: _load)
              : _content(s),
    );
  }

  Widget _photoCard(Map<String, dynamic> s) {
    final c = context.colors;
    return AdminCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(color: c.surfaceAlt, child: AuthImage(path: '/admin/submissions/${widget.submissionId}/image', height: 420)),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text('Resident', style: TextStyle(color: c.muted, fontSize: 13.5)),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
            child: NameCell(name: '${s['userName']}', email: s['userEmail'] as String?, avatarUrl: s['userAvatarUrl'] as String?),
          ),
        ],
      ),
    );
  }

  Widget _analysisCard(Map<String, dynamic> s) {
    final c = context.colors;
    final confidence = (s['confidence'] as num?)?.toDouble();
    return AdminCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AI analysis', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _fact('Suggested category', prettyCategory(s['aiCategory'] as String?)),
          _fact('Confidence', confidence == null ? '-' : '${(confidence * 100).round()}%'),
          _fact('Item', '${s['itemDescription'] ?? '-'}'),
          _fact('Quantity entered', '${s['quantity']}'),
          _fact('Image quality', '${s['imageQuality'] ?? '-'}'),
          _fact('Contaminated', s['isContaminated'] == true ? 'Yes' : 'No'),
          _fact('Submitted', formatDay(s['submittedAt'] as String?), last: true),
          if ((s['reason'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 22),
            Text('${s['reason']}', style: TextStyle(color: c.muted, height: 1.45)),
          ],
        ],
      ),
    );
  }

  Widget _content(Map<String, dynamic> s) {
    final c = context.colors;
    final banner = _autoRejected
        ? Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: c.dangerSoft, borderRadius: BorderRadius.circular(20)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.smart_toy_outlined, color: c.danger),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Rejected automatically by the AI: ${s['rejectionReason'] ?? 'no reason saved'}. If this was a mistake, choose the category and approve it.',
                    style: TextStyle(color: c.danger),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    final decision = _canApprove ? _decisionCard() : _resultCard(s);

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
      children: [
        banner,
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 980) {
            return Column(children: [_photoCard(s), const SizedBox(height: 16), _analysisCard(s), const SizedBox(height: 16), decision]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _photoCard(s)),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: _analysisCard(s)),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: decision),
            ],
          );
        }),
      ],
    );
  }

  Widget _stepButton(IconData icon, VoidCallback? onTap) => IconButton(
        icon: Icon(icon, color: context.scheme.primary),
        onPressed: onTap,
      );

  Widget _decisionCard() {
    final c = context.colors;
    final awardable = _categories.where((c) => (c['pointsPerUnit'] as num) > 0).toList();
    final value = _finalPoints;
    return AdminCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_autoRejected ? 'Approve anyway' : 'Decision', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          LabeledField(
            'Final category',
            child: AppDropdown<String>(
              value: _category,
              hint: 'Choose a category',
              items: [
                for (final cat in awardable)
                  (cat['name'] as String, '${prettyCategory(cat['name'] as String)} (${cat['pointsPerUnit']} pts each)'),
              ],
              onChanged: _busy
                  ? null
                  : (v) => setState(() {
                        _category = v;
                        if (_manual) _points.text = '$_formula';
                      }),
            ),
          ),
          const SizedBox(height: 18),
          LabeledField(
            'Quantity',
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(99)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _stepButton(Icons.remove, (_busy || _quantity <= 1)
                        ? null
                        : () => setState(() {
                              _quantity--;
                              if (_manual) _points.text = '$_formula';
                            })),
                    SizedBox(width: 44, child: Text('$_quantity', textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    _stepButton(Icons.add, (_busy || _quantity >= 100)
                        ? null
                        : () => setState(() {
                              _quantity++;
                              if (_manual) _points.text = '$_formula';
                            })),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            decoration: BoxDecoration(color: c.successSoft, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Points to give', style: TextStyle(color: c.muted)),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(_category == null ? 'Choose a category' : '${value ?? '-'} points',
                          style: TextStyle(fontSize: _category == null ? 16 : 28, fontWeight: FontWeight.w800, color: c.success)),
                    ),
                    if (_category != null)
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 8)),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _manual = !_manual;
                                  if (_manual) _points.text = '$_formula';
                                }),
                        child: Text(_manual ? 'Use formula' : 'Change', style: const TextStyle(fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
                if (_category != null && !_manual)
                  Text('$_perUnit per item x $_quantity', style: TextStyle(color: c.muted, fontSize: 12.5)),
              ],
            ),
          ),
          if (_manual) ...[
            const SizedBox(height: 16),
            LabeledField(
              'Points to give',
              child: TextField(
                controller: _points,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 12),
            LabeledField(
              'Reason for changing the points',
              child: TextField(controller: _reason, maxLength: 200, decoration: const InputDecoration(counterText: '', hintText: 'Required when it differs from the formula')),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.scheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(64, 54)),
            onPressed: (_busy || _category == null) ? null : () => _approve(hold: true),
            icon: const Icon(Icons.event_available_outlined, size: 20),
            label: Text(_busy ? 'Please wait...' : 'Approve, book drop-off'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 54)),
            onPressed: (_busy || _category == null) ? null : () => _approve(),
            icon: const Icon(Icons.check, size: 20),
            label: const Text('Give points now'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
            child: Text('Approve, book drop-off: the resident books a drop-off and gets the points when the branch confirms. Give points now: no drop-off needed.',
                style: TextStyle(fontSize: 12.5, color: c.muted, height: 1.35)),
          ),
          if (_pending) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 54), backgroundColor: c.dangerSoft, foregroundColor: c.danger),
              onPressed: _busy ? null : _reject,
              icon: const Icon(Icons.close, size: 20),
              label: const Text('Reject with a reason'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _resultCard(Map<String, dynamic> s) {
    return AdminCard(
      padding: const EdgeInsets.all(26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Decision', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _fact('Status', statusLabel('${s['status']}')),
          _fact('Final category', prettyCategory(s['finalCategory'] as String?)),
          _fact('Quantity', '${s['quantity']}'),
          _fact('Points given', '${s['pointsAwarded'] ?? 0}'),
          if (s['rejectionReason'] != null) _fact('Reason', '${s['rejectionReason']}'),
          _fact('Reviewed', formatShort(s['reviewedAt'] as String?), last: true),
        ],
      ),
    );
  }
}
