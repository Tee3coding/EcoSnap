import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

void main() {
  group('format helpers', () {
    test('prettyCategory', () {
      expect(prettyCategory('plastic'), 'Plastic');
      expect(prettyCategory('ewaste'), 'E-waste');
      expect(prettyCategory(null), '-');
    });

    test('statusLabel', () {
      expect(statusLabel('pending_review'), 'Waiting for confirmation');
      expect(statusLabel('approved'), 'Approved');
    });

    test('timeAgo', () {
      final now = DateTime.now().toUtc();
      expect(timeAgo(now.toIso8601String()), 'just now');
      expect(timeAgo(now.subtract(const Duration(minutes: 5)).toIso8601String()), '5 min ago');
      expect(timeAgo(null), '');
    });
  });

  group('UserAvatar', () {
    testWidgets('shows the first letter when there is no picture', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: UserAvatar(url: null, name: 'ben'))));
      expect(find.text('B'), findsOneWidget);
    });

    testWidgets('shows a question mark for an empty name', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: UserAvatar(url: null, name: ''))));
      expect(find.text('?'), findsOneWidget);
    });
  });
}
