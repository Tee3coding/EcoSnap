import 'package:flutter/material.dart';

class ComingSoonPage extends StatelessWidget {
  final String title;
  const ComingSoonPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text('$title: coming soon', style: Theme.of(context).textTheme.titleLarge),
    );
  }
}