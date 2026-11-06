import 'package:flutter/material.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/shared/widgets/ui.dart';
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
    final source = await showModalBottomSheet<ImageSource>(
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

  Widget _thumb(String? url, bool active) {
    final c = context.colors;
    final placeholder = Container(
      color: c.surfaceAlt,
      child: Center(child: Icon(Icons.card_giftcard, size: 44, color: c.faint)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1.5,
        child: url == null ? placeholder : Image.network(url, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
      ),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final c = context.colors;
    final active = r['isActive'] == true;
    final description = (r['description'] as String?) ?? '';
    final stock = (r['stockQuantity'] as num).toInt();
    return Opacity(
      opacity: active ? 1 : 0.65,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _thumb(r['imageUrl'] as String?, active),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    Text('${r['pointCost']} points', style: TextStyle(fontWeight: FontWeight.w800, color: c.success)),
                    if (description.isNotEmpty) Text(description, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c.muted)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text('Stock $stock', style: TextStyle(fontSize: 12.5, color: c.muted)),
                        const Spacer(),
                        Text('${r['redeemed']} redeemed', style: TextStyle(fontSize: 12.5, color: c.muted)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: (stock / 60).clamp(0.0, 1.0),
                      minHeight: 7,
                      color: stock < 20 ? c.warn : context.scheme.primary,
                      backgroundColor: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  Tooltip(
                    message: active ? 'Visible to residents' : 'Hidden from residents',
                    child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(r)),
                  ),
                  Text(active ? 'Visible' : 'Hidden', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: active ? c.success : c.muted)),
                  const Spacer(),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                    tooltip: 'Set picture',
                    onPressed: _busy ? null : () => _setImage(r),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: 'Edit',
                    onPressed: _busy ? null : () => _edit(r),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            const SizedBox.shrink(),
            const Spacer(),
            FilledButton.icon(
              onPressed: _busy ? null : _add,
              icon: const Icon(Icons.add),
              label: const Text('Add reward'),
            ),
            IconButton(icon: const Icon(Icons.refresh), tooltip: 'Refresh', onPressed: _reload),
          ],
        ),
        const SizedBox(height: 16),
        const VoucherLookupCard(),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snap.hasError) {
              return Column(
                children: [
                  Text('${snap.error}'),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: _reload, child: const Text('Retry')),
                ],
              );
            }
            final rewards = (snap.data!['rewards'] as List).cast<Map<String, dynamic>>();
            if (rewards.isEmpty) {
              return const EmptyState(icon: Icons.card_giftcard, title: 'No rewards yet', hint: 'Tap "Add reward" to create the first one.');
            }
            return LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 700 ? 3 : (box.maxWidth >= 480 ? 2 : 1));
              const gap = 16.0;
              final w = (box.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(spacing: gap, runSpacing: gap, children: [for (final r in rewards) SizedBox(width: w, child: _card(r))]);
            });
          },
        ),
      ],
    );
  }
}
