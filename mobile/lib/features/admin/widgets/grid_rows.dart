import 'package:flutter/material.dart';

// Lays cards out in [columns] columns where every card in a row is as tall as the tallest one
class EqualGrid extends StatelessWidget {
  final List<Widget> children;
  final int columns;
  final double gap;
  const EqualGrid({super.key, required this.children, required this.columns, this.gap = 20});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.skip(i).take(columns).toList();
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < columns; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < slice.length ? slice[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      );
      if (i + columns < children.length) rows.add(SizedBox(height: gap));
    }
    return Column(children: rows);
  }
}
