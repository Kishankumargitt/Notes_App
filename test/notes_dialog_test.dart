import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notes_app/screens/notes_dialog.dart';

void main() {
  testWidgets('note color options render and can be selected', (tester) async {
    final colors = [
      Colors.white,
      Colors.yellow,
      Colors.green,
      Colors.blue,
      Colors.purple,
      Colors.orange,
      Colors.red,
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => NotesDialog(
                  noteColor: colors,
                  onNoteSaved: (_, _, _, _) async {},
                ),
              ),
              child: const Text('Open note'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open note'));
    await tester.pumpAndSettle();

    expect(find.text('Note color'), findsOneWidget);
    expect(find.bySemanticsLabel('Note color 7'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Note color 7'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
