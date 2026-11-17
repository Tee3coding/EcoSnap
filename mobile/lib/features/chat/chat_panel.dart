import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';

// The chat opened from the floating button: quick options to tap, or type a question
class ChatPanel extends StatefulWidget {
  final ChatController controller;
  const ChatPanel({super.key, required this.controller});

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

  Widget _bubble(ChatMessage m) {
    final c = context.colors;
    final s = context.scheme;
    final bg = m.fromUser ? s.primary : (m.error ? c.dangerSoft : c.surfaceAlt);
    final fg = m.fromUser ? s.onPrimary : (m.error ? c.danger : s.onSurface);
    return Align(
      alignment: m.fromUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8 > 420 ? 420 : MediaQuery.sizeOf(context).width * 0.8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(m.fromUser ? 18 : 4),
            bottomRight: Radius.circular(m.fromUser ? 4 : 18),
          ),
        ),
        child: SelectableText(m.text, style: TextStyle(color: fg, fontSize: 14.5, height: 1.4)),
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

  // The quick options. Big chips on an empty chat, one scrolling row under a conversation.
  Widget _options({required bool compact}) {
    final api = context.read<AuthProvider>().api;
    final chips = [
      for (final o in _chat.options)
        ActionChip(
          label: Text('${o['label']}'),
          labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: compact ? 13 : 14, color: context.scheme.primary),
          backgroundColor: context.scheme.primaryContainer,
          side: BorderSide.none,
          shape: const StadiumBorder(),
          onPressed: _chat.sending ? null : () => _chat.pick(api, o),
        ),
    ];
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
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 6),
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
                _bubble(const ChatMessage(false, 'Hi! I can help with recycling and using EcoSnap. Tap a question below, or type your own.')),
                if (empty) ...[const SizedBox(height: 10), _options(compact: false)],
                for (final m in _chat.messages) _bubble(m),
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
