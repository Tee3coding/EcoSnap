import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecosnap/features/chat/bubble_position.dart';

void main() {
  const area = Size(400, 700);

  group('floating chat button position', () {
    test('it can never be dragged outside the screen', () {
      expect(clampBubble(const Offset(-50, -50), area), const Offset(0, kBubbleMargin));
      expect(clampBubble(const Offset(900, 900), area), Offset(area.width - kBubbleSize, area.height - kBubbleSize - kBubbleMargin));
      expect(clampBubble(const Offset(120, 300), area), const Offset(120, 300));
    });

    test('after a drag it settles against the nearer side', () {
      expect(snapToEdge(const Offset(100, 300), area).dx, kBubbleMargin); // left half
      expect(snapToEdge(const Offset(260, 300), area).dx, area.width - kBubbleSize - kBubbleMargin); // right half
      expect(snapToEdge(const Offset(260, 300), area).dy, 300); // the height is kept
    });

    test('a very small area does not break it', () {
      final p = clampBubble(const Offset(10, 10), const Size(30, 40));
      expect(p.dx, 0);
      expect(p.dy, kBubbleMargin);
    });

    test('the position is saved as a side and a height, and comes back the same', () {
      final spot = snapToEdge(const Offset(300, 420), area);
      final back = decodePosition(encodePosition(spot, area), area);
      expect(back.dx, spot.dx);
      expect((back.dy - spot.dy).abs(), lessThan(1));
      // on a taller screen it is at the same relative height
      final taller = decodePosition(encodePosition(spot, area), const Size(400, 900));
      expect(taller.dy, greaterThan(spot.dy));
    });

    test('with nothing saved, or something unreadable, it starts at the right edge at mid height', () {
      for (final stored in [null, '', 'garbage', 'x,0.5', 'r,abc']) {
        final p = decodePosition(stored, area);
        expect(p.dx, area.width - kBubbleSize - kBubbleMargin);
        expect(p.dy, inInclusiveRange(kBubbleMargin, area.height - kBubbleSize - kBubbleMargin));
      }
    });
  });
}
