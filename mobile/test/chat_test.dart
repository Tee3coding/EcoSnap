import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/bubble_position.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';
import 'package:ecosnap/features/chat/chat_layer.dart';
import 'package:ecosnap/features/chat/chat_panel.dart';
import 'package:ecosnap/features/chat/chat_settings.dart';
import 'package:ecosnap/features/notifications/notification_router.dart';
import 'package:ecosnap/shared/models/app_user.dart';

// A stand-in for the server: records what the chat sends, and answers with fixed text (or whatever onPost says)
class _FakeApi extends ApiClient {
  final List<Map<String, dynamic>> sent = [];
  Future<Map<String, dynamic>> Function(String path, Map<String, dynamic> body)? onPost;

  @override
  Future<Map<String, dynamic>> get(String path) async => {
        'options': [
          {'id': 'points', 'label': 'How do points work?'},
          {'id': 'recycle', 'label': 'What can I recycle?'},
          {'id': 'dropoff', 'label': 'Nearest drop-off'},
        ]
      };

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    sent.add({'path': path, ...body});
    if (onPost != null) return onPost!(path, body);
    return switch (path) {
      '/chat/option' => {'reply': 'You earn points for every item.', 'kind': 'option', 'actions': ['guide'], 'followUps': []},
      '/chat/message' => {'reply': 'Rinse the bottle first.', 'kind': 'ai', 'actions': [], 'followUps': [], 'remaining': 3},
      _ => {'ok': true},
    };
  }
}

class _Auth extends AuthProvider {
  _Auth(ApiClient api, AppUser? u, {AuthStatus s = AuthStatus.signedIn}) : super(api: api) {
    user = u;
    status = s;
  }
}

AppUser _resident() => AppUser.fromJson({'id': 4, 'name': 'Ben', 'email': 'b@x.com', 'role': 'user', 'pointsBalance': 0});
AppUser _admin() => AppUser.fromJson({'id': 1, 'name': 'Admin', 'email': 'a@x.com', 'role': 'admin', 'pointsBalance': 0, 'adminRole': 'super', 'permissions': <String>[]});
AppUser _branch() => AppUser.fromJson({'id': 9, 'name': 'Branch', 'email': 'sunu@branch.ecosnap.local', 'role': 'admin', 'pointsBalance': 0, 'adminRole': 'branch_manager', 'permissions': <String>[]});

Widget _panelApp(_FakeApi api, ChatController chat, {void Function(String)? onAction}) => ChangeNotifierProvider<AuthProvider>.value(
      value: _Auth(api, _resident()),
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SizedBox(height: 600, child: ChatPanel(controller: chat, onAction: onAction ?? (_) {})),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

Future<void> _openPanel(WidgetTester t, _FakeApi api, ChatController chat, {void Function(String)? onAction}) async {
  t.view.physicalSize = const Size(500, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(_panelApp(api, chat, onAction: onAction));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField).last, text);
  await t.tap(find.byIcon(Icons.arrow_upward));
  await t.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ChatSettings.enabled.value = true;
    ChatSettings.suppressed.value = 0;
  });

  group('chat panel', () {
    testWidgets('tapping a quick option shows the question and the answer', (t) async {
      final api = _FakeApi();
      final chat = ChatController();
      await _openPanel(t, api, chat);
      expect(find.textContaining('Hi! I can help'), findsOneWidget);
      await t.tap(find.widgetWithText(ActionChip, 'How do points work?'));
      await t.pumpAndSettle();
      expect(find.text('You earn points for every item.'), findsOneWidget);
      expect(api.sent.single, {'path': '/chat/option', 'optionId': 'points'});
      expect(chat.messages.map((m) => m.fromUser), [true, false]);
    });

    testWidgets('a typed question goes to the assistant with the earlier turns', (t) async {
      final api = _FakeApi();
      final chat = ChatController();
      await _openPanel(t, api, chat);
      await t.tap(find.widgetWithText(ActionChip, 'What can I recycle?'));
      await t.pumpAndSettle();
      await _type(t, 'Can I recycle a bottle?');
      expect(find.text('Rinse the bottle first.'), findsOneWidget);
      final call = api.sent.last;
      expect(call['path'], '/chat/message');
      expect(call['message'], 'Can I recycle a bottle?');
      expect((call['history'] as List).length, 2); // the option question and its answer
      expect(find.textContaining('3 typed questions left today'), findsOneWidget);
    });

    testWidgets('an empty message is not sent', (t) async {
      final api = _FakeApi();
      await _openPanel(t, api, ChatController());
      await _type(t, '   ');
      expect(api.sent, isEmpty);
    });

    testWidgets('an answer can offer buttons; tapping one closes the chat and opens that screen', (t) async {
      final api = _FakeApi()
        ..onPost = (path, body) async => {'reply': 'See the guide.', 'kind': 'ai', 'actions': ['guide', 'dropoff', 'hack'], 'followUps': []};
      String? opened;
      await _openPanel(t, api, ChatController(), onAction: (a) => opened = a);
      await _type(t, 'what can I recycle');
      expect(find.text('Open Recycling guide'), findsOneWidget);
      expect(find.text('Open Drop-off points'), findsOneWidget);
      expect(find.textContaining('hack'), findsNothing); // an action the app does not know is ignored

      await t.tap(find.text('Open Recycling guide'));
      await t.pumpAndSettle();
      expect(opened, 'guide');
      expect(find.byType(ChatPanel), findsNothing);
    });

    testWidgets('only one row of quick options is shown: no suggestion chips under answers', (t) async {
      final api = _FakeApi()
        ..onPost = (path, body) async => {'reply': 'Yes, rinse it.', 'kind': 'ai', 'actions': [], 'followUps': ['Where do I take batteries?', 'What can I recycle?']};
      await _openPanel(t, api, ChatController());
      await _type(t, 'bottle?');
      expect(find.text('Yes, rinse it.'), findsOneWidget);
      expect(find.widgetWithText(ActionChip, 'Where do I take batteries?'), findsNothing); // even if a server still sends them
      expect(find.widgetWithText(ActionChip, 'What can I recycle?'), findsOneWidget); // only the one options row
    });

    testWidgets('a failed request shows the reason with Retry, which asks again without repeating the question', (t) async {
      var calls = 0;
      final api = _FakeApi()
        ..onPost = (path, body) async {
          calls++;
          if (calls == 1) throw ApiException('You are asking too fast. Try again in 20 seconds.', 429);
          return {'reply': 'Rinse the bottle first.', 'kind': 'ai', 'actions': [], 'followUps': [], 'remaining': 3};
        };
      final chat = ChatController();
      await _openPanel(t, api, chat);
      await _type(t, 'hello');
      expect(find.text('You are asking too fast. Try again in 20 seconds.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Rinse the bottle first.'), findsOneWidget);
      expect(find.text('You are asking too fast. Try again in 20 seconds.'), findsNothing);
      expect(find.text('hello'), findsOneWidget); // the question is not shown twice
      expect(calls, 2);
      // the failed attempt is not part of the history sent later
      await _type(t, 'again');
      final history = (api.sent.last['history'] as List).cast<Map>();
      expect(history.any((h) => '${h['text']}'.contains('too fast')), isFalse);
    });

    testWidgets('a busy-fallback answer shows its note and no thumbs; a refusal has no thumbs either', (t) async {
      final api = _FakeApi()
        ..onPost = (path, body) async => {
              'reply': 'Show the code to the staff.',
              'kind': 'fallback',
              'notice': 'The assistant is busy, so here is the closest answer:',
              'actions': [],
              'followUps': [],
            };
      await _openPanel(t, api, ChatController());
      await _type(t, 'voucher');
      expect(find.text('The assistant is busy, so here is the closest answer:'), findsOneWidget);
      expect(find.text('Show the code to the staff.'), findsOneWidget);
      expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);

      api.onPost = (path, body) async => {'reply': 'I can only help with recycling and EcoSnap.', 'kind': 'refusal', 'actions': [], 'followUps': []};
      await _type(t, 'joke');
      expect(find.byIcon(Icons.thumb_up_outlined), findsNothing);
    });

    testWidgets('thumbs appear only under typed AI answers, and a rating can be given once', (t) async {
      final api = _FakeApi();
      final chat = ChatController();
      await _openPanel(t, api, chat);
      await t.tap(find.widgetWithText(ActionChip, 'How do points work?'));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.thumb_up_outlined), findsNothing); // an option answer

      await _type(t, 'bottle?');
      expect(find.text('Was this helpful?'), findsOneWidget);
      await t.tap(find.byIcon(Icons.thumb_up_outlined));
      await t.pumpAndSettle();
      expect(api.sent.last, {'path': '/chat/feedback', 'rating': 'up'});
      expect(find.text('Thanks for the feedback'), findsOneWidget);
      expect(find.byIcon(Icons.thumb_up), findsOneWidget);
      expect(chat.messages.last.rating, 'up');
    });

    testWidgets('thumbs down offers a comment that is sent only if written', (t) async {
      final api = _FakeApi();
      await _openPanel(t, api, ChatController());
      await _type(t, 'bottle?');
      await t.tap(find.byIcon(Icons.thumb_down_outlined));
      await t.pumpAndSettle();
      expect(find.text('What was wrong?'), findsOneWidget);
      await t.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'It was wrong');
      await t.tap(find.text('Send'));
      await t.pumpAndSettle();
      expect(api.sent.last, {'path': '/chat/feedback', 'rating': 'down', 'comment': 'It was wrong'});

      await _type(t, 'second?');
      await t.tap(find.byIcon(Icons.thumb_down_outlined));
      await t.pumpAndSettle();
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      expect(api.sent.last, {'path': '/chat/feedback', 'rating': 'down'}); // no comment key at all
    });

    testWidgets('Clear chat empties it at once, and an answer still on its way is thrown away', (t) async {
      final waiting = Completer<Map<String, dynamic>>();
      final api = _FakeApi()..onPost = (path, body) => waiting.future;
      final chat = ChatController();
      await _openPanel(t, api, chat);
      await t.enterText(find.byType(TextField).last, 'hello');
      await t.tap(find.byIcon(Icons.arrow_upward));
      await t.pump();
      expect(chat.sending, isTrue);

      await t.tap(find.byIcon(Icons.delete_outline)); // no confirmation
      await t.pump();
      expect(chat.messages, isEmpty);
      expect(chat.sending, isFalse);
      expect(find.text('hello'), findsNothing);

      waiting.complete({'reply': 'Late answer', 'kind': 'ai', 'actions': [], 'followUps': []});
      await t.pumpAndSettle();
      expect(find.text('Late answer'), findsNothing);
      expect(chat.messages, isEmpty);
    });
  });

  group('assistant button', () {
    // a screen with the button layer over it, as MaterialApp.builder does in the real app
    Future<void> pumpApp(WidgetTester t, AppUser? user, {AuthStatus status = AuthStatus.signedIn, Size size = const Size(400, 800)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      addTearDown(t.view.resetViewInsets);
      await t.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: _Auth(_FakeApi(), user, s: status),
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: AppTheme.light(),
          builder: (context, child) => ChatLayer(child: child ?? const SizedBox.shrink()),
          home: Scaffold(body: Center(child: Builder(builder: (context) => ElevatedButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('second page')))), child: const Text('next'))))),
        ),
      ));
      await t.pumpAndSettle();
    }

    final bubbleIcon = find.byIcon(Icons.chat_bubble_rounded);
    Rect bubbleRect(WidgetTester t) => Rect.fromCenter(center: t.getRect(bubbleIcon).center, width: kBubbleSize, height: kBubbleSize);

    testWidgets('residents see a small button at the right edge', (t) async {
      await pumpApp(t, _resident());
      expect(bubbleIcon, findsOneWidget);
      final r = bubbleRect(t);
      expect(r.width, kBubbleSize);
      expect(r.right, lessThanOrEqualTo(400 - kBubbleMargin + 0.5));
      expect(r.center.dx, greaterThan(200));
    });

    testWidgets('administrators, branch managers and signed-out visitors never see it', (t) async {
      await pumpApp(t, _admin());
      expect(bubbleIcon, findsNothing);
      await pumpApp(t, _branch());
      expect(bubbleIcon, findsNothing);
      await pumpApp(t, null, status: AuthStatus.signedOut);
      expect(bubbleIcon, findsNothing);
    });

    testWidgets('it stays on other screens too', (t) async {
      await pumpApp(t, _resident());
      await t.tap(find.text('next'));
      await t.pumpAndSettle();
      expect(find.text('second page'), findsOneWidget);
      expect(bubbleIcon, findsOneWidget);
    });

    testWidgets('it hides while the keyboard is open and comes back after', (t) async {
      await pumpApp(t, _resident());
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();
      expect(bubbleIcon, findsNothing);
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(bubbleIcon, findsOneWidget);
    });

    testWidgets('a screen can ask for it to be hidden (the camera), and it returns afterwards', (t) async {
      await pumpApp(t, _resident());
      ChatSettings.suppress();
      await t.pump();
      await t.pump();
      expect(bubbleIcon, findsNothing);
      ChatSettings.release();
      await t.pump();
      await t.pump();
      expect(bubbleIcon, findsOneWidget);
    });

    testWidgets('the Profile switch hides and shows it', (t) async {
      await pumpApp(t, _resident());
      await ChatSettings.setEnabled(4, false);
      await t.pumpAndSettle();
      expect(bubbleIcon, findsNothing);
      await ChatSettings.setEnabled(4, true);
      await t.pumpAndSettle();
      expect(bubbleIcon, findsOneWidget);
    });

    testWidgets('the switch is remembered for each account', (t) async {
      await ChatSettings.setEnabled(4, false);
      await ChatSettings.setEnabled(5, true);
      ChatSettings.enabled.value = true;
      await ChatSettings.load(4);
      expect(ChatSettings.enabled.value, isFalse);
      await ChatSettings.load(5);
      expect(ChatSettings.enabled.value, isTrue);
      await ChatSettings.load(99); // never set: on by default
      expect(ChatSettings.enabled.value, isTrue);
    });

    testWidgets('dragging it to the left makes it settle at the left edge, and it stays above the bottom area', (t) async {
      await pumpApp(t, _resident());
      await t.drag(bubbleIcon, const Offset(-300, 700));
      await t.pumpAndSettle();
      final r = bubbleRect(t);
      expect(r.left, kBubbleMargin);
      expect(r.bottom, lessThanOrEqualTo(800 - 96 + 0.5)); // never over the bottom bar area
    });

    testWidgets('it cannot be dragged off the screen', (t) async {
      await pumpApp(t, _resident());
      await t.drag(bubbleIcon, const Offset(900, -2000));
      await t.pumpAndSettle();
      final r = bubbleRect(t);
      expect(r.right, lessThanOrEqualTo(400));
      expect(r.top, greaterThanOrEqualTo(0));
    });

    testWidgets('its position is remembered for the next time', (t) async {
      await pumpApp(t, _resident());
      await t.drag(bubbleIcon, const Offset(-300, -150));
      await t.pumpAndSettle();
      final before = bubbleRect(t);
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, _resident());
      final after = bubbleRect(t);
      expect(after.left, before.left);
      expect((after.top - before.top).abs(), lessThan(2));
    });

    testWidgets('tapping it opens the assistant', (t) async {
      await pumpApp(t, _resident());
      await t.tap(bubbleIcon);
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsOneWidget);
      expect(find.textContaining('Hi! I can help'), findsOneWidget);
    });

    testWidgets('tapping it again closes the chat; it never opens a second one', (t) async {
      await pumpApp(t, _resident());
      await t.tap(bubbleIcon);
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsOneWidget);
      expect(bubbleIcon, findsNothing); // the button is now a close button
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      await t.tap(find.byIcon(Icons.close_rounded));
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsNothing);
      expect(bubbleIcon, findsOneWidget);

      // open, close, open again: always exactly one chat
      await t.tap(bubbleIcon);
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsOneWidget);
      await t.tap(find.byIcon(Icons.close_rounded));
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsNothing);
    });

    testWidgets('closing the chat another way (its own close button) turns the button back', (t) async {
      await pumpApp(t, _resident());
      await t.tap(bubbleIcon);
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.close)); // the chat's own close button
      await t.pumpAndSettle();
      expect(find.byType(ChatPanel), findsNothing);
      expect(bubbleIcon, findsOneWidget);
    });

    testWidgets('holding it hides it, with Undo and Turn off', (t) async {
      await pumpApp(t, _resident());
      await t.longPress(bubbleIcon);
      await t.pumpAndSettle();
      expect(bubbleIcon, findsNothing);
      expect(find.textContaining('Assistant hidden'), findsOneWidget);

      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(bubbleIcon, findsOneWidget);

      await t.longPress(bubbleIcon);
      await t.pumpAndSettle();
      await t.tap(find.text('Turn off'));
      await t.pumpAndSettle();
      expect(ChatSettings.enabled.value, isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('chat_enabled_4'), isFalse);
      expect(bubbleIcon, findsNothing);
    });
  });
}

