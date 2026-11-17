import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecosnap/core/theme/app_theme.dart';
import 'package:ecosnap/features/admin/assistant/faq_form_dialog.dart';

// Opens the dialog and keeps whatever it returns
Future<void> _open(WidgetTester t, {Map<String, dynamic>? faq, required void Function(Object?) onResult}) async {
  t.view.physicalSize = const Size(1000, 1200);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async => onResult(await showDialog<Map<String, dynamic>>(context: context, builder: (_) => FaqFormDialog(faq: faq))),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

Finder get _question => find.byType(TextFormField).at(0);
Finder get _answer => find.byType(TextFormField).at(1);

void main() {
  testWidgets('a new FAQ needs a question and an answer', (t) async {
    Object? result = 'untouched';
    await _open(t, onResult: (r) => result = r);
    expect(find.text('Add FAQ'), findsOneWidget);
    expect(find.text('Delete this FAQ'), findsNothing);

    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Enter the question'), findsOneWidget);
    expect(find.text('Enter the answer'), findsOneWidget);
    expect(result, 'untouched'); // still open

    await t.enterText(_question, 'How do I use my voucher?');
    await t.enterText(_answer, 'Show the code to the staff.');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(result, {'question': 'How do I use my voucher?', 'answer': 'Show the code to the staff.', 'keywords': <String>[], 'isActive': true});
  });

  testWidgets('keywords are added with Enter, lower-cased, without repeats, and can be removed', (t) async {
    Object? result;
    await _open(t, onResult: (r) => result = r);
    await t.enterText(find.byType(TextField).at(2), '  Voucher ');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    await t.enterText(find.byType(TextField).at(2), 'voucher, Baucar, 兑换');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(find.byType(InputChip), findsNWidgets(3)); // voucher, baucar, 兑换

    await t.tap(find.descendant(of: find.widgetWithText(InputChip, 'baucar'), matching: find.byIcon(Icons.clear)));
    await t.pump();
    expect(find.byType(InputChip), findsNWidgets(2));

    await t.enterText(_question, 'Q? question');
    await t.enterText(_answer, 'An answer');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect((result as Map)['keywords'], ['voucher', '兑换']);
  });

  testWidgets('a keyword that was typed but not yet added still counts when saving', (t) async {
    Object? result;
    await _open(t, onResult: (r) => result = r);
    await t.enterText(_question, 'How do I redeem?');
    await t.enterText(_answer, 'In Rewards.');
    await t.enterText(find.byType(TextField).at(2), 'redeem');
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect((result as Map)['keywords'], ['redeem']);
  });

  testWidgets('at most 12 keywords', (t) async {
    await _open(t, onResult: (_) {});
    await t.enterText(find.byType(TextField).at(2), List.generate(14, (i) => 'k$i').join(','));
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pump();
    expect(find.byType(InputChip), findsNWidgets(12));
    expect(find.text('At most 12 keywords'), findsOneWidget);
  });

  testWidgets('editing shows the saved values, and Delete is offered', (t) async {
    Object? result;
    await _open(t, faq: {'id': 3, 'question': 'Q one', 'answer': 'A one', 'keywords': ['voucher', 'baucar'], 'isActive': false}, onResult: (r) => result = r);
    expect(find.text('Edit FAQ'), findsOneWidget);
    expect(find.text('Q one'), findsOneWidget);
    expect(find.text('A one'), findsOneWidget);
    expect(find.byType(InputChip), findsNWidgets(2));
    expect(tester(t).value, isFalse); // hidden stays hidden

    await t.tap(find.text('Delete this FAQ'));
    await t.pumpAndSettle();
    expect(result, {'delete': true});
  });
}

// the "Visible to the assistant" switch
Switch tester(WidgetTester t) => t.widget<Switch>(find.byType(Switch));
