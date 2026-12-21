import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<SemanticsNode> pumpInput(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: const Scaffold(body: CkInput(label: 'Nombre completo')),
      ),
    );
    await tester.pump();
    return tester.getSemantics(find.byType(TextField));
  }

  testWidgets('exposes its label as the accessible name of the field', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final node = await pumpInput(tester);

    expect(node.label, 'Nombre completo');
    expect(
      'Nombre completo'.allMatches(node.label).length,
      1,
      reason: 'the label must be exposed once, on the field itself',
    );
    handle.dispose();
  });

  testWidgets('keeps the field exposed as an editable text field', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final node = await pumpInput(tester);

    expect(node, isSemantics(label: 'Nombre completo', isTextField: true));
    handle.dispose();
  });

  testWidgets('names the field by its label, not its placeholder', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: const Scaffold(
          body: CkInput(label: 'Correo', placeholder: 'tu@correo.com'),
        ),
      ),
    );
    await tester.pump();
    final field = find.byType(TextField);
    expect(tester.getSemantics(field).label, 'Correo');
    expect(tester.getSemantics(field).hint, 'tu@correo.com');

    await tester.enterText(field, 'ana@cerkya.com');
    await tester.pump();
    expect(tester.getSemantics(field).label, 'Correo');
    handle.dispose();
  });
}
