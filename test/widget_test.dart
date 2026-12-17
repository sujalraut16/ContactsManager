import 'package:contacts_manager/presentation/widgets/contact_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('contact form rejects invalid email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContactForm(
            onSubmit: (_) async {},
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Ada');
    await tester.enterText(find.byType(TextFormField).at(2), 'invalid');
    await tester.enterText(find.byType(TextFormField).at(3), '1234567');
    await tester.scrollUntilVisible(
      find.text('Save contact'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save contact'));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
  });
}
