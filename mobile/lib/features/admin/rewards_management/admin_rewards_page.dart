import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
import 'package:ecosnap/features/admin/widgets/admin_widgets.dart';
import 'package:http_parser/http_parser.dart' show MediaType;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/admin/rewards_management/reward_form_dialog.dart';
import 'package:ecosnap/features/admin/rewards_management/voucher_lookup_card.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

class AdminRewardsPage extends StatefulWidget {
  const AdminRewardsPage({super.key});

  @override
  State<AdminRewardsPage> createState() => _AdminRewardsPageState();
}

class _AdminRewardsPageState extends State<AdminRewardsPage> {
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  ApiClient get _api => context.read<AuthProvider>().api;

  Future<Map<String, dynamic>> _load() => _api.get('/admin/rewards');

  void _reload() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _fail(ApiException e) async {
    if (e.status == 401) {
      await context.read<AuthProvider>().logout();
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _save(Future<Map<String, dynamic>> Function() action, String okMessage) async {
    setState(() {
      _busy = true;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
      if (mounted) _reload();
    } on ApiException catch (e) {
      await _fail(e);
      if (mounted) _reload(); // a partly done save (reward created, picture failed) should show up
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _add() async {
    final data = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => const RewardFormDialog());
    if (data == null || !mounted) return;
    final bytes = data.remove('imageBytes') as List<int>?;
    final imageName = data.remove('imageName') as String? ?? 'reward.jpg';
    await _save(() async {
      final res = await _api.post('/admin/rewards', data);
      if (bytes == null) return res;
      final id = (res['reward'] as Map)['id'];
      try {
        return await _api.uploadFile('/admin/rewards/$id/image',
            field: 'photo', bytes: bytes, filename: imageName, contentType: _type(imageName));
      } on ApiException catch (e) {
        // The reward exists already; only the picture failed
        throw ApiException('Reward added, but the picture failed: ${e.message}', e.status);
      }
    }, bytes == null ? 'Reward added.' : 'Reward added with picture.');
  }

  Future<void> _edit(Map<String, dynamic> r) async {
    final data = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => RewardFormDialog(reward: r));
    if (data == null || !mounted) return;
    final bytes = data.remove('imageBytes') as List<int>?;
    final imageName = data.remove('imageName') as String? ?? 'reward.jpg';
    await _save(() async {
      final res = await _api.patch('/admin/rewards/${r['id']}', data);
      if (bytes == null) return res;
      return _api.uploadFile('/admin/rewards/${r['id']}/image',
          field: 'photo', bytes: bytes, filename: imageName, contentType: _type(imageName));
    }, 'Reward updated.');
  }

  Future<void> _toggle(Map<String, dynamic> r) async {
    final active = r['isActive'] == true;
    await _save(
      () => _api.patch('/admin/rewards/${r['id']}', {'isActive': !active}),
      active ? 'Reward hidden from residents.' : 'Reward is visible again.',
    );
  }

  MediaType _type(String name) {
    final ext = name.toLowerCase().split('.').last;
    if (ext == 'png') return MediaType('image', 'png');
    if (ext == 'webp') return MediaType('image', 'webp');
    return MediaType('image', 'jpeg');
  }

  // Pick a picture for the voucher / reward and upload it
  Future<void> _setImage(Map<String, dynamic> r) async {
    // The website has no camera, so the file picker opens straight away. Only a phone asks camera or gallery.
    final source = kIsWeb ? ImageSource.gallery : await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final name = file.name.isEmpty ? 'reward.jpg' : file.name;
      await _save(
        () => _api.uploadFile('/admin/rewards/${r['id']}/image',
            field: 'photo', bytes: bytes, filename: name, contentType: _type(name)),
        'Picture saved.',
      );
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open the picture.')));
    }
  }

  Widget _thumb(String? url) {
    final c = context.colors;
    final placeholder = Container(
      color: c.surfaceAlt,
      child: Center(child: Icon(Icons.card_giftcard, size: 44, color: c.faint)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 1.6,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
      ),
    );
  }

  Widget _roundIcon(IconData icon, String tip, VoidCallback? onTap) {
    final c = context.colors;
    return IconButton.filled(
      style: IconButton.styleFrom(backgroundColor: c.surfaceAlt, foregroundColor: context.scheme.onSurface, minimumSize: const Size(46, 46)),
      icon: Icon(icon, size: 21),
      tooltip: tip,
      onPressed: onTap,
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final c = context.colors;
    final active = r['isActive'] == true;
    final stock = (r['stockQuantity'] as num).toInt();
    return Opacity(
      opacity: active ? 1 : 0.6,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(r['imageUrl'] as String?),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('${r['pointCost']} points', style: TextStyle(fontWeight: FontWeight.w800, color: c.success, fontSize: 15)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text('Stock $stock', style: TextStyle(fontSize: 13.5, color: c.muted)),
                        const Spacer(),
                        Text('${r['redeemed']} redeemed', style: TextStyle(fontSize: 13.5, color: c.muted)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: (stock / 60).clamp(0.0, 1.0),
                      minHeight: 8,
                      color: stock < 20 ? c.warn : context.scheme.primary,
                      backgroundColor: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Divider(color: c.line),
              const SizedBox(height: 8),
              Row(
                children: [
                  Switch(value: active, onChanged: _busy ? null : (_) => _toggle(r)),
                  const SizedBox(width: 6),
                  Text(active ? 'Visible' : 'Hidden', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: active ? c.success : c.muted)),
                  const Spacer(),
                  _roundIcon(Icons.image_outlined, 'Set picture', _busy ? null : () => _setImage(r)),
                  const SizedBox(width: 8),
                  _roundIcon(Icons.edit_outlined, 'Edit', _busy ? null : () => _edit(r)),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminPage(
      onSearch: (v) => setState(() => _query = v.trim().toLowerCase()),
      actions: [AdminActionButton('Add reward', icon: Icons.add, filled: true, onPressed: _busy ? null : _add)],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 6, 24, 32),
        children: [
          const VoucherLookupCard(),
          const SizedBox(height: 20),
          FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
              }
              if (snap.hasError) return ErrorState('${snap.error}', onRetry: _reload);
              final all = (snap.data!['rewards'] as List).cast<Map<String, dynamic>>();
              final rewards = all.where((r) => _query.isEmpty || '${r['name']}'.toLowerCase().contains(_query)).toList();
              if (all.isEmpty) {
                return const EmptyState(icon: Icons.card_giftcard, title: 'No rewards yet', hint: 'Tap "Add reward" to create the first one.');
              }
              return LayoutBuilder(builder: (context, box) {
                final cols = box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 700 ? 3 : (box.maxWidth >= 480 ? 2 : 1));
                const gap = 20.0;
                final w = (box.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(spacing: gap, runSpacing: gap, children: [for (final r in rewards) SizedBox(width: w, child: _card(r))]);
              });
            },
          ),
        ],
      ),
    );
  }
}
