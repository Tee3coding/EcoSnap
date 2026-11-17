import 'package:flutter/foundation.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/features/locations/dropoff_widgets.dart';

class ChatMessage {
  final bool fromUser;
  final String text;
  final bool error;
  const ChatMessage(this.fromUser, this.text, {this.error = false});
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
  List<Map<String, String>> get _history => [
        for (final m in messages.where((m) => !m.error).toList().reversed.take(8).toList().reversed) {'role': m.fromUser ? 'user' : 'bot', 'text': m.text},
      ];

  void _add(ChatMessage m) {
    messages.add(m);
    notifyListeners();
  }

  // A quick option: answered from the app's own data, so it does not use up a typed question
  Future<void> pick(ApiClient api, Map<String, dynamic> option) async {
    if (sending) return;
    _add(ChatMessage(true, '${option['label']}'));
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
      _add(ChatMessage(false, '${data['reply']}'));
    } on ApiException catch (e) {
      _add(ChatMessage(false, e.message, error: true));
    } finally {
      sending = false;
      notifyListeners();
    }
  }

  // A typed question: goes to Gemini
  Future<void> send(ApiClient api, String text) async {
    final question = text.trim();
    if (question.isEmpty || sending) return;
    final history = _history;
    _add(ChatMessage(true, question));
    sending = true;
    notifyListeners();
    try {
      final data = await api.post('/chat/message', {'message': question, 'history': history});
      remaining = (data['remaining'] as num?)?.toInt();
      _add(ChatMessage(false, '${data['reply']}'));
    } on ApiException catch (e) {
      _add(ChatMessage(false, e.message, error: true));
    } finally {
      sending = false;
      notifyListeners();
    }
  }
}
