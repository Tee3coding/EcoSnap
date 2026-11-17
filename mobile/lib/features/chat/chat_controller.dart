import 'package:flutter/foundation.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';

// What kind of answer a message is. Thumbs are only offered under 'ai' answers (typed questions answered by Gemini).
enum ChatKind { user, ai, option, fallback, refusal, error }

class ChatMessage {
  final bool fromUser;
  final String text;
  final ChatKind kind;
  final List<String> actions; // screens the answer offers a button for
  final String? notice; // for example "The assistant is busy, so here is the closest answer:"
  final Future<void> Function()? retry; // set on an error: sends the same request again
  String? rating; // 'up' or 'down' once the resident has rated the answer

  ChatMessage({
    required this.fromUser,
    required this.text,
    this.kind = ChatKind.ai,
    this.actions = const [],
    this.notice,
    this.retry,
  });

  bool get error => kind == ChatKind.error;
  bool get canRate => !fromUser && kind == ChatKind.ai;
}

// The conversation with the recycling assistant. It lives only while the app is open: nothing is saved.
class ChatController extends ChangeNotifier {
  // used if the options cannot be loaded, so the panel is never empty
  static const _fallbackOptions = [
    {'id': 'points', 'label': 'How do points work?'},
    {'id': 'recycle', 'label': 'What can I recycle?'},
    {'id': 'dropoff', 'label': 'Nearest drop-off'},
    {'id': 'photo', 'label': 'Why was my photo rejected?'},
    {'id': 'schedule', 'label': 'How do I book a drop-off?'},
    {'id': 'voucher', 'label': 'How do I redeem a reward?'},
  ];

  final List<ChatMessage> messages = [];
  List<Map<String, dynamic>> options = [for (final o in _fallbackOptions) {...o}];
  bool sending = false;
  int? remaining; // typed questions left today, known after the first answer
  bool _optionsLoaded = false;
  int _epoch = 0; // bumped by clear(): answers that arrive after it are dropped

  Future<void> loadOptions(ApiClient api) async {
    if (_optionsLoaded) return;
    try {
      final data = await api.get('/chat/options');
      options = (data['options'] as List).cast<Map<String, dynamic>>();
      _optionsLoaded = true;
      notifyListeners();
    } on ApiException {
      // keep the fallback list
    }
  }

  // The last few turns the server may use as context (errors are not part of the conversation)
  List<Map<String, String>> _historyBefore(int count) => [
        for (final m in messages.take(count).where((m) => !m.error).toList().reversed.take(8).toList().reversed)
          {'role': m.fromUser ? 'user' : 'bot', 'text': m.text},
      ];

  void _add(ChatMessage m) {
    messages.add(m);
    notifyListeners();
  }

  void _removeError(ChatMessage m) {
    messages.remove(m);
    notifyListeners();
  }

  // Empties the chat at once (no confirmation). An answer still on its way is thrown away.
  void clear() {
    _epoch++;
    messages.clear();
    remaining = null;
    sending = false;
    notifyListeners();
  }

  ChatMessage _fromReply(Map<String, dynamic> data, ChatKind fallbackKind) {
    final kind = switch (data['kind']) {
      'option' => ChatKind.option,
      'fallback' => ChatKind.fallback,
      'refusal' => ChatKind.refusal,
      'ai' => ChatKind.ai,
      _ => fallbackKind,
    };
    return ChatMessage(
      fromUser: false,
      text: '${data['reply']}',
      kind: kind,
      actions: [for (final a in (data['actions'] as List? ?? const [])) '$a'],
      notice: data['notice'] as String?,
    );
  }

  // A quick option: answered from the app's own data, so it does not use up a typed question
  Future<void> pick(ApiClient api, Map<String, dynamic> option) async {
    if (sending) return;
    _add(ChatMessage(fromUser: true, text: '${option['label']}', kind: ChatKind.user));
    await _runOption(api, option);
  }

  Future<void> _runOption(ApiClient api, Map<String, dynamic> option) async {
    final epoch = _epoch;
    sending = true;
    notifyListeners();
    try {
      final body = <String, dynamic>{'optionId': option['id']};
      if (option['id'] == 'dropoff') {
        final here = await currentPosition(); // null when location is off or not allowed
        if (here != null) {
          body['lat'] = here.latitude;
          body['lng'] = here.longitude;
        }
      }
      final data = await api.post('/chat/option', body);
      if (epoch != _epoch) return;
      _add(_fromReply(data, ChatKind.option));
    } on ApiException catch (e) {
      if (epoch != _epoch) return;
      late ChatMessage failed;
      failed = ChatMessage(
        fromUser: false,
        text: e.message,
        kind: ChatKind.error,
        retry: () async {
          _removeError(failed);
          await _runOption(api, option);
        },
      );
      _add(failed);
    } finally {
      if (epoch == _epoch) {
        sending = false;
        notifyListeners();
      }
    }
  }

  // A typed question (or a follow-up chip): goes to Gemini
  Future<void> send(ApiClient api, String text) async {
    final question = text.trim();
    if (question.isEmpty || sending) return;
    final history = _historyBefore(messages.length);
    _add(ChatMessage(fromUser: true, text: question, kind: ChatKind.user));
    await _runTyped(api, question, history);
  }

  Future<void> _runTyped(ApiClient api, String question, List<Map<String, String>> history) async {
    final epoch = _epoch;
    sending = true;
    notifyListeners();
    try {
      final data = await api.post('/chat/message', {'message': question, 'history': history});
      if (epoch != _epoch) return;
      remaining = (data['remaining'] as num?)?.toInt() ?? remaining;
      _add(_fromReply(data, ChatKind.ai));
    } on ApiException catch (e) {
      if (epoch != _epoch) return;
      late ChatMessage failed;
      failed = ChatMessage(
        fromUser: false,
        text: e.message,
        kind: ChatKind.error,
        retry: () async {
          _removeError(failed);
          await _runTyped(api, question, history);
        },
      );
      _add(failed);
    } finally {
      if (epoch == _epoch) {
        sending = false;
        notifyListeners();
      }
    }
  }

  // Thumbs under a typed answer. The rating is kept even if sending it fails; nothing else is sent.
  Future<void> rate(ApiClient api, ChatMessage message, String rating, {String? comment}) async {
    if (message.rating != null || !message.canRate) return;
    message.rating = rating;
    notifyListeners();
    try {
      await api.post('/chat/feedback', {'rating': rating, if (rating == 'down' && (comment ?? '').trim().isNotEmpty) 'comment': comment!.trim()});
    } on ApiException {
      // the thumbs stay selected; a lost rating is not worth an error message
    }
  }
}
