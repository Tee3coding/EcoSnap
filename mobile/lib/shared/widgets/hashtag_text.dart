import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

// Post text where every #hashtag is tappable
class HashtagText extends StatefulWidget {
  final String text;
  final void Function(String tag) onTag; // called with the tag including the #
  final TextStyle? style;
  const HashtagText({super.key, required this.text, required this.onTag, this.style});

  @override
  State<HashtagText> createState() => _HashtagTextState();
}

class _HashtagTextState extends State<HashtagText> {
  static final _tag = RegExp(r'#[\p{L}\p{N}_]+', unicode: true);
  final List<TapGestureRecognizer> _recognizers = [];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _tag.allMatches(widget.text)) {
      if (m.start > last) spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      final tag = m.group(0)!;
      final recognizer = TapGestureRecognizer()..onTap = () => widget.onTag(tag);
      _recognizers.add(recognizer);
      spans.add(TextSpan(
        text: tag,
        style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600),
        recognizer: recognizer,
      ));
      last = m.end;
    }
    if (last < widget.text.length) spans.add(TextSpan(text: widget.text.substring(last)));
    return Text.rich(TextSpan(style: widget.style, children: spans));
  }
}
