import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, CkInput input) => tester.pumpWidget(
    MaterialApp(
      theme: CkTheme.light,
      home: Scaffold(body: input),
    ),
  );

  Finder errorIcon() => find.descendant(
    of: find.byType(CkInput),
    matching: find.byIcon(CkIcons.error),
  );

  testWidgets(
    'an invalid field with no message shows an error icon, not only a red border',
    (tester) async {
      await pump(tester, const CkInput(label: 'Correo', invalid: true));
      expect(errorIcon(), findsOneWidget);
    },
  );

  testWidgets('a valid field shows no error icon', (tester) async {
    await pump(tester, const CkInput(label: 'Correo'));
    expect(errorIcon(), findsNothing);
  });

  testWidgets('a field with an error message keeps the message as its cue', (
    tester,
  ) async {
    await pump(
      tester,
      const CkInput(label: 'Correo', error: 'Revisa el correo'),
    );
    expect(find.text('Revisa el correo'), findsOneWidget);
    expect(errorIcon(), findsNothing);
  });

  testWidgets('an invalid field keeps its own suffix', (tester) async {
    await pump(
      tester,
      const CkInput(label: 'Clave', invalid: true, obscurable: true),
    );
    expect(find.byIcon(CkIcons.visible), findsOneWidget);
  });
}
