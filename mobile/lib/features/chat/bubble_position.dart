import 'dart:math' as math;
import 'dart:ui';

// Where the floating chat button may sit. Kept apart from the widgets so it can be tested.
const double kBubbleSize = 52;
const double kBubbleMargin = 8;

double _clamp(double v, double lo, double hi) => hi < lo ? lo : math.min(math.max(v, lo), hi);

// Keeps the whole button inside the area (the part of the screen above the bottom bar)
Offset clampBubble(Offset p, Size area) => Offset(
      _clamp(p.dx, 0, area.width - kBubbleSize),
      _clamp(p.dy, kBubbleMargin, area.height - kBubbleSize - kBubbleMargin),
    );

// After a drag the button settles against the nearer side edge, so it never sits in the middle of the content
Offset snapToEdge(Offset p, Size area) {
  final onLeft = p.dx + kBubbleSize / 2 < area.width / 2;
  final y = clampBubble(p, area).dy;
  return Offset(onLeft ? kBubbleMargin : math.max(kBubbleMargin, area.width - kBubbleSize - kBubbleMargin), y);
}

// The position as "side and how far down" (0 to 1), so it survives a change of screen size
String encodePosition(Offset p, Size area) {
  final right = p.dx + kBubbleSize / 2 >= area.width / 2;
  final span = math.max(1.0, area.height - kBubbleSize - 2 * kBubbleMargin);
  final fy = _clamp((p.dy - kBubbleMargin) / span, 0, 1);
  return '${right ? 'r' : 'l'},${fy.toStringAsFixed(3)}';
}

Offset decodePosition(String? stored, Size area, {double defaultFy = 0.55}) {
  var right = true;
  var fy = defaultFy;
  final parts = (stored ?? '').split(',');
  if (parts.length == 2 && (parts[0] == 'l' || parts[0] == 'r')) {
    right = parts[0] == 'r';
    fy = double.tryParse(parts[1])?.clamp(0.0, 1.0) ?? defaultFy;
  }
  final span = math.max(1.0, area.height - kBubbleSize - 2 * kBubbleMargin);
  return snapToEdge(Offset(right ? area.width : 0, kBubbleMargin + fy * span), area);
}
