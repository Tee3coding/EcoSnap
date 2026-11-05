import 'package:flutter/material.dart';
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
    final placeholder = Container(
      width: 56,
      height: 56,
      color: Colors.black12,
      child: Icon(Icons.card_giftcard, color: active ? null : Colors.grey),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: url == null
          ? placeholder
          : Image.network(url, width: 56, height: 56, fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => placeholder),
    );
  }

  Widget _card(Map<String, dynamic> r) {
    final active = r['isActive'] == true;
    final description = (r['description'] as String?) ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            _thumb(r['imageUrl'] as String?, active),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text('${r['name']}', style: Theme.of(context).textTheme.titleMedium),
                      ),
                      if (!active) ...[
                        const SizedBox(width: 8),
                        const Text('Hidden', style: TextStyle(color: Colors.red)),
                      ],
                    ],
                  ),
                  Text('${r['pointCost']} points - Stock ${r['stockQuantity']} - Redeemed ${r['redeemed']}'),
                  if (description.isNotEmpty)
                    Text(description, style: const TextStyle(color: Colors.grey)),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add_photo_alternate_outlined),
              tooltip: 'Set picture',
              onPressed: _busy ? null : () => _setImage(r),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit',
              onPressed: _busy ? null : () => _edit(r),
            ),
            Tooltip(
              message: active ? 'Visible to residents' : 'Hidden from residents',
              child: Switch(value: active, onChanged: _busy ? null : (_) => _toggle(r)),
            ),
          ],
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
            Text('Rewards', style: Theme.of(context).textTheme.headlineSmall),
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
              return const Center(child: Text('No rewards yet. Tap "Add reward".'));
            }
            return Column(children: [for (final r in rewards) _card(r)]);
          },
        ),
      ],
    );
  }
}
