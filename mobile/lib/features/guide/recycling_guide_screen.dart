import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/ui.dart';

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
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => context.read<AuthProvider>().api.get('/guide');

  static const _icons = {
    'plastic': Icons.local_drink_outlined,
    'paper': Icons.description_outlined,
    'glass': Icons.wine_bar_outlined,
    'metal': Icons.settings_outlined,
    'organic': Icons.eco_outlined,
    'ewaste': Icons.devices_other_outlined,
  };

  static const _tones = {
    'plastic': Tone.info,
    'paper': Tone.accent,
    'glass': Tone.success,
    'metal': Tone.neutral,
    'organic': Tone.success,
    'ewaste': Tone.danger,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('Recycling guide')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const SkeletonList();
          if (snap.hasError) return ErrorState('${snap.error}', onRetry: () => setState(() => _future = _load()));
          final cats = (snap.data!['categories'] as List).cast<Map<String, dynamic>>();
          final general = (snap.data!['generalTips'] as List).cast<String>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: c.infoSoft, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: c.info),
                    const SizedBox(width: 12),
                    const Expanded(child: Text('Take a clear photo with Scan. Points are given once an administrator confirms it.', style: TextStyle(fontSize: 13))),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              for (final cat in cats)
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      leading: IconTile(_icons[cat['name']] ?? Icons.recycling, tone: _tones[cat['name']] ?? Tone.neutral),
                      title: Text(prettyCategory(cat['name'] as String?), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      subtitle: Text('${cat['pointsPerUnit']} points per item', style: TextStyle(color: c.muted, fontSize: 12.5)),
                      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if ((cat['description'] as String?)?.isNotEmpty == true) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${cat['description']}')),
                        if ((cat['tips'] as List).isEmpty) Text('No tips yet.', style: TextStyle(color: c.faint)),
                        for (final t in (cat['tips'] as List).cast<String>())
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.check_rounded, size: 18, color: c.success),
                                const SizedBox(width: 8),
                                Expanded(child: Text(t)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              if (general.isNotEmpty) ...[
                const SectionHeader('General tips'),
                for (final t in general) AppRow(leading: const IconTile(Icons.lightbulb_outline, tone: Tone.accent), title: t),
              ],
            ],
          );
        },
      ),
    );
  }
}
