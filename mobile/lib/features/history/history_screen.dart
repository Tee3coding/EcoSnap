import 'package:flutter/material.dart';
import 'package:ecosnap/features/history/history_tab.dart';

// History is no longer a bottom tab: it opens from Home ("See all") or from a notification
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recent activity')),
      body: const HistoryTab(reloadToken: 0),
    );
  }
}
