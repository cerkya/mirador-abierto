import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<SemanticsNode> pumpChip(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Center(
            child: CkChip(label: 'Otro', selected: true, onTap: () {}),
          ),
        ),
      ),
    );
    return tester.getSemantics(find.byType(CkChip));
  }

  testWidgets('announces its label exactly once', (tester) async {
    final handle = tester.ensureSemantics();
    final node = await pumpChip(tester);

    expect(node.label, 'Otro');
    expect(
      'Otro'.allMatches(node.label).length,
      1,
      reason: 'the label must not be merged with the child Text',
    );
    handle.dispose();
  });

  testWidgets('is still exposed as a selected, tappable button', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpChip(tester);

    expect(
      tester.getSemantics(find.byType(CkChip)),
      isSemantics(
        label: 'Otro',
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
