import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/auth_image.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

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
  bool _manual = false; // the admin sets the points by hand instead of the formula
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
      final awardable =
          cats.where((c) => (c['pointsPerUnit'] as num) > 0).map((c) => c['name'] as String);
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

  bool get _pending => _s?['status'] == 'pending_review';
  bool get _autoRejected => _s?['autoRejected'] == true;
  bool get _canApprove => _pending || _autoRejected;

  int get _perUnit {
    final c = _categories.firstWhere((c) => c['name'] == _category,
        orElse: () => <String, dynamic>{'pointsPerUnit': 0});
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

  Future<void> _approve() async {
    final value = _finalPoints;
    if (_category == null) return;
    if (value == null || value < 1 || value > 10000) {
      setState(() {
        _error = 'Enter points from 1 to 10000.';
      });
      return;
    }
    final adjusted = _manual && value != _formula;
    final reason = _reason.text.trim();
    if (adjusted && reason.length < 3) {
      setState(() {
        _error = 'Please give a reason for changing the points.';
      });
      return;
    }

    final name = _s!['userName'];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm item received'),
        content: Text(
          'Confirm that you received this item.\n\n'
          '$name will receive $value points for $_quantity x ${prettyCategory(_category)}.'
          '${adjusted ? '\n\nThe formula would give $_formula points. Reason for the change: $reason' : ''}'
          '${_autoRejected ? '\n\nThis photo was rejected automatically. Approving it overrides that decision.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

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
      });
      messenger.showSnackBar(SnackBar(
          content: Text('Approved. ${data['submission']['pointsAwarded']} points given to $name.')));
      navigator.pop(true);
    } on ApiException catch (e) {
      await _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject photo'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 255,
          decoration: const InputDecoration(
              labelText: 'Reason (shown to the resident)', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Reject')),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    if (reason.length < 3) {
      setState(() => _error = 'Please give a reason (at least 3 characters).');
      return;
    }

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

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey))),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Submission #${widget.submissionId}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _s == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error ?? 'Could not load this submission'),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ],
                  ),
                )
              : _content(),
    );
  }

  Widget _content() {
    final s = _s!;
    final confidence = (s['confidence'] as num?)?.toDouble();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: AuthImage(path: '/admin/submissions/${widget.submissionId}/image', height: 320),
              ),
            ),
            const SizedBox(height: 16),
            if (_autoRejected)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.smart_toy_outlined),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Rejected automatically by the AI: ${s['rejectionReason'] ?? 'no reason saved'}\n'
                          'If this was a mistake, choose the category below and approve it.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          UserAvatar(url: s['userAvatarUrl'] as String?, name: '${s['userName']}'),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${s['userName']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text('${s['userEmail']}', style: const TextStyle(color: Colors.grey)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    _row('Submitted', formatDate(s['submittedAt'] as String?)),
                    _row('Status', _autoRejected ? 'Rejected automatically' : statusLabel(s['status'] as String)),
                    _row('AI suggestion',
                        '${prettyCategory(s['aiCategory'] as String?)}'
                        '${confidence != null ? '  (${(confidence * 100).round()}% confidence)' : ''}'),
                    _row('Item', '${s['itemDescription'] ?? '-'}'),
                    _row('AI note', '${s['reason'] ?? '-'}'),
                    _row('Photo quality', '${s['imageQuality'] ?? '-'}'),
                    _row('Contaminated', s['isContaminated'] == true ? 'Yes' : 'No'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_canApprove) _decisionCard() else _resultCard(s),
          ],
        ),
      ),
    );
  }

  Widget _decisionCard() {
    final awardable = _categories.where((c) => (c['pointsPerUnit'] as num) > 0).toList();
    final value = _finalPoints;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_autoRejected ? 'Approve this photo anyway' : 'Confirm this recycling item',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Final category', border: OutlineInputBorder()),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _category,
                  hint: const Text('Choose a category'),
                  items: [
                    for (final c in awardable)
                      DropdownMenuItem(
                        value: c['name'] as String,
                        child: Text('${prettyCategory(c['name'] as String)}  (${c['pointsPerUnit']} pts each)'),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                            _category = v;
                            if (_manual) _points.text = '$_formula';
                          }),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Quantity'),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: (_busy || _quantity <= 1)
                      ? null
                      : () => setState(() {
                            _quantity--;
                            if (_manual) _points.text = '$_formula';
                          }),
                ),
                Text('$_quantity', style: Theme.of(context).textTheme.titleMedium),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: (_busy || _quantity >= 100)
                      ? null
                      : () => setState(() {
                            _quantity++;
                            if (_manual) _points.text = '$_formula';
                          }),
                ),
              ],
            ),
            const Divider(),
            Text(
              _category == null
                  ? 'Choose a category to see the points'
                  : 'Formula: $_formula points ($_perUnit per item x $_quantity)',
              style: const TextStyle(color: Colors.grey),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Set the points by hand'),
              subtitle: const Text('Use this for a bonus, a damaged item, or a mixed batch'),
              value: _manual,
              onChanged: (_busy || _category == null)
                  ? null
                  : (v) => setState(() {
                        _manual = v;
                        if (v) _points.text = '$_formula';
                      }),
            ),
            if (_manual) ...[
              TextField(
                controller: _points,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(labelText: 'Points to give', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Reason for changing the points',
                  helperText: 'Required when the points differ from the formula',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 4),
            Text(
              _category == null ? '' : 'Points to give: ${value ?? '-'}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: (_busy || _category == null) ? null : _approve,
              icon: const Icon(Icons.check),
              label: Text(_busy ? 'Please wait...' : 'Approve & give points'),
            ),
            if (_pending) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _reject,
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                icon: const Icon(Icons.close),
                label: const Text('Reject'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _resultCard(Map<String, dynamic> s) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row('Final category', prettyCategory(s['finalCategory'] as String?)),
            _row('Quantity', '${s['quantity']}'),
            _row('Points given', '${s['pointsAwarded']}'),
            if (s['rejectionReason'] != null) _row('Reason', '${s['rejectionReason']}'),
            _row('Reviewed', formatDate(s['reviewedAt'] as String?)),
          ],
        ),
      ),
    );
  }
}
