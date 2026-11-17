import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/bubble_position.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';
import 'package:ecosnap/features/chat/chat_panel.dart';

// Puts the small round chat button over the page. It is only used on the resident home screen.
//  - small (52 px), and it fades a little when nobody is touching it
//  - drag it anywhere; it settles against the nearer side edge and remembers where you left it
//  - tap to open the chat; press and hold to hide it until the app is opened again
class ChatBubbleHost extends StatefulWidget {
  final Widget child;
  const ChatBubbleHost({super.key, required this.child});

  @override
  State<ChatBubbleHost> createState() => _ChatBubbleHostState();
}

class _ChatBubbleHostState extends State<ChatBubbleHost> {
  final ChatController _chat = ChatController();
  Offset? _pos;
  String? _stored; // the saved position, read once
  bool _storedRead = false;
  bool _dragging = false;
  bool _faded = false;
  bool _hidden = false;
  Timer? _fadeTimer;

  String get _key => 'chat_bubble_${context.read<AuthProvider>().user?.id}'; // one position per account

  @override
  void initState() {
    super.initState();
    _readStored();
    _touched();
  }

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _chat.dispose();
    super.dispose();
  }

  Future<void> _readStored() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _stored = prefs.getString(_key);
    } catch (_) {
      // no saved position: the default is used
    }
    if (mounted) setState(() => _storedRead = true);
  }

  Future<void> _save(Size area) async {
    if (_pos == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, encodePosition(_pos!, area));
    } catch (_) {
      // the position is just not remembered
    }
  }

  // any touch makes it fully visible again; a few seconds later it fades
  void _touched() {
    _fadeTimer?.cancel();
    if (_faded && mounted) setState(() => _faded = false);
    _fadeTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && !_dragging) setState(() => _faded = true);
    });
  }

  Future<void> _open() async {
    _touched();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => FractionallySizedBox(heightFactor: 0.72, child: ChatPanel(controller: _chat)),
    );
    _touched();
  }

  void _hide() {
    setState(() => _hidden = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Assistant hidden. It comes back when you open the app again.'),
        action: SnackBarAction(label: 'Undo', onPressed: () => setState(() => _hidden = false)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final area = Size(box.maxWidth, box.maxHeight);
      if (_storedRead) _pos ??= decodePosition(_stored, area);
      // the screen changed size (rotation, keyboard): keep the button inside it
      final pos = _pos == null ? null : clampBubble(_pos!, area);
      return Stack(
        children: [
          widget.child,
          if (pos != null && !_hidden)
            AnimatedPositioned(
              duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              left: pos.dx,
              top: pos.dy,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: _faded && !_dragging ? 0.55 : 1,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _open,
                  onLongPress: _hide,
                  onPanStart: (_) {
                    _fadeTimer?.cancel();
                    setState(() {
                      _dragging = true;
                      _faded = false;
                    });
                  },
                  onPanUpdate: (d) => setState(() => _pos = clampBubble((_pos ?? pos) + d.delta, area)),
                  onPanEnd: (_) {
                    setState(() {
                      _dragging = false;
                      _pos = snapToEdge(_pos ?? pos, area);
                    });
                    _save(area);
                    _touched();
                  },
                  child: Tooltip(
                    message: 'Recycling assistant',
                    triggerMode: TooltipTriggerMode.manual, // the long press is used to hide the button, not for the tooltip
                    child: Container(
                      width: kBubbleSize,
                      height: kBubbleSize,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _dragging ? 0.30 : 0.18), blurRadius: _dragging ? 14 : 8, offset: const Offset(0, 3))],
                      ),
                      child: Icon(Icons.chat_bubble_rounded, color: Theme.of(context).colorScheme.onPrimary, size: 24),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
