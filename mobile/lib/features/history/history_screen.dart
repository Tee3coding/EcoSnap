import 'package:flutter/material.dart';
import 'package:ecosnap/features/history/history_tab.dart';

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
