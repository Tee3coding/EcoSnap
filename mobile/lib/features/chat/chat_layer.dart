import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/bubble_position.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';
import 'package:ecosnap/features/chat/chat_panel.dart';
import 'package:ecosnap/features/chat/chat_settings.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';

// Puts the small round assistant button over every screen of the signed-in resident app (MaterialApp.builder).
//  - never shown to administrators or branch managers, or when signed out
//  - hidden while the keyboard is open, on screens that ask for it (the camera), and when Profile switches it off
//  - small (52 px), fades a little when idle, and always stays above the bottom bar area
//  - drag it anywhere; it settles against the nearer side edge and remembers where you left it
//  - tap to open the chat, tap again to close it (it turns into a close button while the chat is open);
//    press and hold to hide it until the app is opened again
class ChatLayer extends StatefulWidget {
  final Widget child;
  const ChatLayer({super.key, required this.child});

  @override
  State<ChatLayer> createState() => _ChatLayerState();
}

class _ChatLayerState extends State<ChatLayer> {
  static const _bottomReserve = 96.0; // room for the bottom bar
  static const _topReserve = 56.0; // room for an app bar

  final ChatController _chat = ChatController();
  Offset? _pos;
  String? _stored; // the saved position, read once per account
  bool _storedRead = false;
  bool _dragging = false;
  bool _faded = false;
  bool _hidden = false; // hidden by a long press, until the app is opened again
  bool _panelOpen = false; // the chat is open: the button closes it instead of opening another
  int? _userId;
  Timer? _fadeTimer;

  String get _key => 'chat_bubble_$_userId'; // one position per account

  @override
  void dispose() {
    _fadeTimer?.cancel();
    _chat.dispose();
    super.dispose();
  }

  // A different person signed in (or out): forget the chat and read that account's settings
  void _accountChanged(int? id) {
    _userId = id;
    _chat.clear();
    _pos = null;
    _stored = null;
    _storedRead = false;
    _hidden = false;
    if (id == null) return;
    ChatSettings.load(id);
    () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        _stored = prefs.getString(_key);
      } catch (_) {
        // no saved position: the default is used
      }
      if (mounted && _userId == id) setState(() => _storedRead = true);
    }();
    _touched();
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

  Future<void> _toggle() async {
    _touched();
    if (_panelOpen) {
      navigatorKey.currentState?.maybePop(); // closes the chat; never a second one on top
      return;
    }
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;
    setState(() => _panelOpen = true);
    await showModalBottomSheet<void>(
      context: ctx,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => FractionallySizedBox(heightFactor: 0.72, child: ChatPanel(controller: _chat)),
    );
    if (mounted) setState(() => _panelOpen = false);
    _touched();
  }

  // Press and hold: hidden for now, with a way back or to switch it off for good
  void _hide() {
    setState(() => _hidden = true);
    final messenger = ScaffoldMessenger.of(context);
    final id = _userId;
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Row(
          children: [
            const Expanded(child: Text('Assistant hidden. It comes back when you open the app again.')),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                ChatSettings.setEnabled(id, false);
              },
              child: const Text('Turn off'),
            ),
            TextButton(
              onPressed: () {
                messenger.hideCurrentSnackBar();
                if (mounted) setState(() => _hidden = false);
              },
              child: const Text('Undo'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final resident = auth.status == AuthStatus.signedIn && auth.user != null && !auth.user!.isAdmin;
    final id = resident ? auth.user!.id : null;
    if (id != _userId) _accountChanged(id);

    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final pad = MediaQuery.paddingOf(context);
    return Stack(
      children: [
        widget.child,
        if (resident && !keyboardOpen)
          Positioned.fill(
            child: ListenableBuilder(
              listenable: Listenable.merge([ChatSettings.enabled, ChatSettings.suppressed]),
              builder: (context, _) {
                if (!ChatSettings.enabled.value || ChatSettings.suppressed.value > 0 || _hidden) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(top: pad.top + _topReserve, bottom: pad.bottom + _bottomReserve),
                  child: LayoutBuilder(builder: (context, box) {
                    final area = Size(box.maxWidth, box.maxHeight);
                    if (_storedRead) _pos ??= decodePosition(_stored, area);
                    // the screen changed size (rotation): keep the button inside it
                    final pos = _pos == null ? null : clampBubble(_pos!, area);
                    return Stack(children: [if (pos != null) _bubble(context, pos, area)]);
                  }),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _bubble(BuildContext context, Offset pos, Size area) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedPositioned(
      duration: _dragging ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      left: pos.dx,
      top: pos.dy,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: _faded && !_dragging ? 0.55 : 1,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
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
          child: Semantics(
            button: true,
            label: _panelOpen ? 'Close the recycling assistant' : 'Recycling assistant',
            child: Container(
              width: kBubbleSize,
              height: kBubbleSize,
              decoration: BoxDecoration(
                color: scheme.primary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _dragging ? 0.30 : 0.18), blurRadius: _dragging ? 14 : 8, offset: const Offset(0, 3))],
              ),
              child: Icon(_panelOpen ? Icons.close_rounded : Icons.chat_bubble_rounded, color: scheme.onPrimary, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
