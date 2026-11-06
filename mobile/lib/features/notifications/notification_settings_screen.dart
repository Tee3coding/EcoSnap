import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

// Choose which optional notifications to receive. Points, rejections, redemptions and
// warnings from an administrator are always sent.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  static const _options = [
    ('reminders', 'Reminders', 'The daily recycling reminder and voucher expiry reminders'),
    ('community', 'Community', 'New followers, new posts from people you follow, comments and replies'),
    ('announcements', 'Announcements', 'Messages from the EcoSnap team to all residents'),
  ];

  Map<String, dynamic>? _prefs;
  String? _error;
  bool _saving = false;

  ApiClient get _api => context.read<AuthProvider>().api;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.get('/me/notification-preferences');
      if (mounted) {
        setState(() {
          _prefs = res['preferences'] as Map<String, dynamic>;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _set(String key, bool value) async {
    final before = _prefs![key];
    setState(() {
      _prefs![key] = value;
      _saving = true;
    });
    try {
      final res = await _api.patch('/me/notification-preferences', {key: value});
      if (mounted) setState(() => _prefs = res['preferences'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _prefs![key] = before);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notification settings')),
      body: _prefs == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _load, child: const Text('Retry')),
                    ]),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < _options.length; i++) ...[
                        SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                          title: Text(_options[i].$2, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                          subtitle: Text(_options[i].$3),
                          value: _prefs![_options[i].$1] == true,
                          onChanged: _saving ? null : (v) => _set(_options[i].$1, v),
                        ),
                        if (i < _options.length - 1) const Divider(indent: 20, endIndent: 20),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: context.colors.infoSoft, borderRadius: BorderRadius.circular(20)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, color: context.colors.info),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'You will always get notifications about points you earn, photos that were not accepted, '
                          'rewards you redeem and messages from an administrator about your account.',
                          style: TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
