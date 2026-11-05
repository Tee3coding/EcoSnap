import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';

// What each kind of waste is worth, plus tips on how to recycle it
class RecyclingGuideScreen extends StatefulWidget {
  const RecyclingGuideScreen({super.key});

  @override
  State<RecyclingGuideScreen> createState() => _RecyclingGuideScreenState();
}

class _RecyclingGuideScreenState extends State<RecyclingGuideScreen> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AuthProvider>().api.get('/guide');
  }

  static const _icons = {
    'plastic': Icons.local_drink_outlined,
    'paper': Icons.description_outlined,
    'glass': Icons.wine_bar_outlined,
    'metal': Icons.settings_outlined,
    'organic': Icons.eco_outlined,
    'ewaste': Icons.devices_other_outlined,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recycling guide')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${snap.error}'),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => setState(() => _future = context.read<AuthProvider>().api.get('/guide')),
                  child: const Text('Retry'),
                ),
              ]),
            );
          }
          final cats = (snap.data!['categories'] as List).cast<Map<String, dynamic>>();
          final general = (snap.data!['generalTips'] as List).cast<String>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('Take a clear photo of the item, then send it with Scan waste. '
                  'Points are given when an administrator confirms it.'),
              const SizedBox(height: 12),
              for (final c in cats)
                Card(
                  child: ExpansionTile(
                    leading: Icon(_icons[c['name']] ?? Icons.recycling),
                    title: Text(prettyCategory(c['name'] as String?)),
                    subtitle: Text('${c['pointsPerUnit']} points per item'),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((c['description'] as String?)?.isNotEmpty == true) Text('${c['description']}'),
                      for (final t in (c['tips'] as List).cast<String>())
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.lightbulb_outline, size: 16),
                              const SizedBox(width: 8),
                              Expanded(child: Text(t)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (general.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text('General tips', style: Theme.of(context).textTheme.titleMedium),
                for (final t in general)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lightbulb_outline),
                    title: Text(t),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
