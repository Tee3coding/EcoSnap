import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/chat_actions.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';

// The chat opened from the floating button: quick options to tap, or type a question.
// Under an answer: buttons to open a screen, and thumbs (typed answers only).
class ChatPanel extends StatefulWidget {
  final ChatController controller;
  final void Function(String action) onAction;
  const ChatPanel({super.key, required this.controller, this.onAction = openChatAction});

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();

  ChatController get _chat => widget.controller;

  @override
  void initState() {
    super.initState();
    _chat.addListener(_onChange);
    _chat.loadOptions(context.read<AuthProvider>().api);
  }

  @override
  void dispose() {
    _chat.removeListener(_onChange);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // a new message: show it
  void _onChange() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
    });
  }

  void _send() {
    final text = _input.text;
    if (text.trim().isEmpty || _chat.sending) return;
    _input.clear();
    _chat.send(context.read<AuthProvider>().api, text);
  }

  void _action(String action) {
    Navigator.of(context).pop(); // close the chat, then open the screen
    widget.onAction(action);
  }

  Future<void> _rate(ChatMessage m, String rating) async {
    final api = context.read<AuthProvider>().api;
    String? comment;
    if (rating == 'down') {
      comment = await showDialog<String>(context: context, builder: (_) => const _CommentDialog());
    }
    if (!mounted) return;
    _chat.rate(api, m, rating, comment: comment);
  }

  Widget _bubble(ChatMessage m) {
    final c = context.colors;
    final s = context.scheme;
    final bg = m.fromUser ? s.primary : (m.error ? c.dangerSoft : c.surfaceAlt);
    final fg = m.fromUser ? s.onPrimary : (m.error ? c.danger : s.onSurface);
    final width = MediaQuery.sizeOf(context).width * 0.8;
    return Align(
      alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: width > 420 ? 420 : width),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.fromUser ? 18 : 4),
            bottomRight: Radius.circular(m.fromUser ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (m.notice != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(m.notice!, style: TextStyle(color: c.muted, fontSize: 12.5, height: 1.3))),
            SelectableText(m.text, style: TextStyle(color: fg, fontSize: 14.5, height: 1.4)),
          ],
        ),
      ),
    );
  }

  Widget _typing() {
    final c = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: c.surfaceAlt, borderRadius: BorderRadius.circular(18)),
        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: c.muted)),
      ),
    );
  }

  Widget _chip(String label, VoidCallback? onTap, {bool compact = false}) {
    return ActionChip(
      label: Text(label),
      labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 13.5, color: context.scheme.primary),
      backgroundColor: context.scheme.primaryContainer,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      onPressed: onTap,
    );
  }

  // Everything that sits under an answer
  Widget _extras(ChatMessage m) {
    final c = context.colors;
    final s = context.scheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.error && m.retry != null)
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 4),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, shape: const StadiumBorder()),
                onPressed: _chat.sending ? null : () => m.retry!(),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ),
          if (m.actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final a in m.actions)
                    if (chatActionLabels[a] != null)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, shape: const StadiumBorder()),
                        onPressed: () => _action(a),
                        icon: Icon(chatActionLabels[a]!.$2, size: 18),
                        label: Text(chatActionLabels[a]!.$1),
                      ),
                ],
              ),
            ),
          if (m.canRate)
            Padding(
              padding: const EdgeInsets.only(left: 4, top: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(m.rating == null ? 'Was this helpful?' : 'Thanks for the feedback', style: TextStyle(fontSize: 12, color: c.muted)),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Helpful',
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    color: m.rating == 'up' ? s.primary : c.muted,
                    icon: Icon(m.rating == 'up' ? Icons.thumb_up : Icons.thumb_up_outlined),
                    onPressed: m.rating == null ? () => _rate(m, 'up') : null,
                  ),
                  IconButton(
                    tooltip: 'Not helpful',
                    visualDensity: VisualDensity.compact,
                    iconSize: 20,
                    color: m.rating == 'down' ? c.danger : c.muted,
                    icon: Icon(m.rating == 'down' ? Icons.thumb_down : Icons.thumb_down_outlined),
                    onPressed: m.rating == null ? () => _rate(m, 'down') : null,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // The quick options. Big chips on an empty chat, one scrolling row under a conversation.
  Widget _options({required bool compact}) {
    final api = context.read<AuthProvider>().api;
    final chips = [for (final o in _chat.options) _chip('${o['label']}', _chat.sending ? null : () => _chat.pick(api, o), compact: compact)];
    if (!compact) return Wrap(spacing: 8, runSpacing: 8, children: chips);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: chips.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => chips[i],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.scheme;
    final empty = _chat.messages.isEmpty;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 4, 6),
            child: Row(
              children: [
                Container(width: 40, height: 40, decoration: BoxDecoration(color: s.primaryContainer, shape: BoxShape.circle), child: Icon(Icons.eco_outlined, color: s.primary)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Recycling assistant', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      Text('Ask about recycling or EcoSnap', style: TextStyle(fontSize: 12.5, color: c.muted)),
                    ],
                  ),
                ),
                IconButton(icon: const Icon(Icons.delete_outline), tooltip: 'Clear chat', onPressed: empty ? null : _chat.clear),
                IconButton(icon: const Icon(Icons.close), tooltip: 'Close', onPressed: () => Navigator.of(context).pop()),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              children: [
                _bubble(ChatMessage(fromUser: false, text: 'Hi! I can help with recycling and using EcoSnap. Tap a question below, or type your own.')),
                if (empty) ...[const SizedBox(height: 10), _options(compact: false)],
                for (var i = 0; i < _chat.messages.length; i++) ...[
                  _bubble(_chat.messages[i]),
                  if (!_chat.messages[i].fromUser) _extras(_chat.messages[i]),
                ],
                if (_chat.sending) _typing(),
              ],
            ),
          ),
          if (!empty) Padding(padding: const EdgeInsets.only(bottom: 8), child: _options(compact: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _focus,
                    enabled: !_chat.sending,
                    maxLength: 500,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(hintText: 'Type a question', counterText: '', contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: _chat.sending ? null : _send, tooltip: 'Send', icon: const Icon(Icons.arrow_upward)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              _chat.remaining != null && _chat.remaining! <= 5
                  ? '${_chat.remaining} typed questions left today. The quick options are unlimited.'
                  : 'Typed answers come from AI and can be wrong. For points and rules, use the quick options.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: c.faint),
            ),
          ),
        ],
      ),
    );
  }
}

// After a thumbs down: an optional comment, sent only if the resident writes one
class _CommentDialog extends StatefulWidget {
  const _CommentDialog();

  @override
  State<_CommentDialog> createState() => _CommentDialogState();
}

class _CommentDialogState extends State<_CommentDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: const Text('What was wrong?'),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: 300,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(hintText: 'Optional. Only what you write here is sent.'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Skip')),
        FilledButton(onPressed: () => Navigator.pop(context, _text.text), child: const Text('Send')),
      ],
    );
  }
}
