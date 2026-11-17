import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ecosnap/core/network/api_client.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';
import 'package:ecosnap/features/chat/bubble_position.dart';
import 'package:ecosnap/features/chat/chat_bubble_host.dart';
import 'package:ecosnap/features/chat/chat_controller.dart';
import 'package:ecosnap/features/chat/chat_panel.dart';

// A stand-in for the server: records what the chat sends and answers with fixed text
class _FakeApi extends ApiClient {
  final List<Map<String, dynamic>> sent = [];
  bool failMessages = false;

  @override
  Future<Map<String, dynamic>> get(String path) async => {
        'options': [
          {'id': 'points', 'label': 'How do points work?'},
          {'id': 'recycle', 'label': 'What can I recycle?'},
        ]
      };

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    sent.add({'path': path, ...body});
    if (path == '/chat/option') return {'reply': 'You earn points for every item.'};
    if (failMessages) throw ApiException('You have used your 30 questions for today.', 429);
    return {'reply': 'Rinse the bottle first.', 'remaining': 3};
  }
}

Widget _app(_FakeApi api, Widget child) => ChangeNotifierProvider<AuthProvider>.value(
      value: AuthProvider(api: api),
      child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: child)),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('chat panel', () {
    testWidgets('tapping a quick option shows the question and the answer', (t) async {
      final api = _FakeApi();
      final chat = ChatController();
      await t.pumpWidget(_app(api, ChatPanel(controller: chat)));
      await t.pumpAndSettle();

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
      await t.pumpWidget(_app(api, ChatPanel(controller: chat)));
      await t.pumpAndSettle();

      await t.tap(find.widgetWithText(ActionChip, 'What can I recycle?'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Can I recycle a bottle?');
      await t.tap(find.byIcon(Icons.arrow_upward));
      await t.pumpAndSettle();

      expect(find.text('Rinse the bottle first.'), findsOneWidget);
      final call = api.sent.last;
      expect(call['path'], '/chat/message');
      expect(call['message'], 'Can I recycle a bottle?');
      expect((call['history'] as List).length, 2); // the option question and its answer
      expect(chat.remaining, 3);
      expect(find.textContaining('3 typed questions left today'), findsOneWidget);
    });

    testWidgets('an empty message is not sent', (t) async {
      final api = _FakeApi();
      await t.pumpWidget(_app(api, ChatPanel(controller: ChatController())));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '   ');
      await t.tap(find.byIcon(Icons.arrow_upward));
      await t.pumpAndSettle();
      expect(api.sent, isEmpty);
    });

    testWidgets('a refused question shows the reason in the chat', (t) async {
      final api = _FakeApi()..failMessages = true;
      final chat = ChatController();
      await t.pumpWidget(_app(api, ChatPanel(controller: chat)));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'hello');
      await t.tap(find.byIcon(Icons.arrow_upward));
      await t.pumpAndSettle();

      expect(find.text('You have used your 30 questions for today.'), findsOneWidget);
      expect(chat.messages.last.error, isTrue);
      // a failed answer is not sent back to the server as part of the conversation later
      await t.enterText(find.byType(TextField), 'again');
      await t.tap(find.byIcon(Icons.arrow_upward));
      await t.pumpAndSettle();
      final history = (api.sent.last['history'] as List).cast<Map>();
      expect(history.any((h) => h['text'] == 'You have used your 30 questions for today.'), isFalse);
    });
  });

  group('floating button', () {
    Future<void> pumpHost(WidgetTester t, {Size size = const Size(400, 700)}) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_app(_FakeApi(), const ChatBubbleHost(child: SizedBox.expand())));
      await t.pumpAndSettle();
    }

    testWidgets('it starts small, at the right edge', (t) async {
      await pumpHost(t);
      final box = t.getRect(find.byIcon(Icons.chat_bubble_rounded));
      final bubble = t.getRect(find.byTooltip('Recycling assistant'));
      expect(bubble.width, kBubbleSize);
      expect(bubble.right, lessThanOrEqualTo(400 - kBubbleMargin + 0.5));
      expect(box.center.dx, greaterThan(200));
    });

    testWidgets('dragging it to the left side makes it settle against the left edge', (t) async {
      await pumpHost(t);
      await t.drag(find.byTooltip('Recycling assistant'), const Offset(-300, -100));
      await t.pumpAndSettle();
      final bubble = t.getRect(find.byTooltip('Recycling assistant'));
      expect(bubble.left, kBubbleMargin);
      expect(bubble.top, greaterThanOrEqualTo(kBubbleMargin));
    });

    testWidgets('it cannot be dragged off the screen', (t) async {
      await pumpHost(t);
      await t.drag(find.byTooltip('Recycling assistant'), const Offset(500, 2000));
      await t.pumpAndSettle();
      final bubble = t.getRect(find.byTooltip('Recycling assistant'));
      expect(bubble.bottom, lessThanOrEqualTo(700 - kBubbleMargin + 0.5));
      expect(bubble.right, lessThanOrEqualTo(400));
    });

    testWidgets('its position is remembered for the next time', (t) async {
      await pumpHost(t);
      await t.drag(find.byTooltip('Recycling assistant'), const Offset(-300, -150));
      await t.pumpAndSettle();
      final before = t.getRect(find.byTooltip('Recycling assistant'));

      // open the app again: a new host reads the saved position
      await t.pumpWidget(const SizedBox());
      await pumpHost(t);
      final after = t.getRect(find.byTooltip('Recycling assistant'));
      expect(after.left, before.left);
      expect((after.top - before.top).abs(), lessThan(2));
    });

    testWidgets('tapping it opens the assistant, and holding it hides it', (t) async {
      await pumpHost(t);
      await t.tap(find.byTooltip('Recycling assistant'));
      await t.pumpAndSettle();
      expect(find.text('Recycling assistant'), findsWidgets);
      expect(find.textContaining('Hi! I can help'), findsOneWidget);

      await t.tap(find.byIcon(Icons.close));
      await t.pumpAndSettle();
      await t.longPress(find.byTooltip('Recycling assistant'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Recycling assistant'), findsNothing);
      expect(find.textContaining('Assistant hidden'), findsOneWidget);

      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Recycling assistant'), findsOneWidget);
    });
  });
}
