import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _hint = 'Ej.: el edificio tiene portería, preguntar por Ana en recepción';

Future<Text> _hintText(WidgetTester tester, {required bool multiline}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: CkTheme.light,
      home: Scaffold(
        body: SizedBox(
          width: 240,
          child: CkInput(
            label: 'Notas',
            placeholder: _hint,
            multiline: multiline,
          ),
        ),
      ),
    ),
  );
  return tester.widget<Text>(find.text(_hint));
}

void main() {
  testWidgets('a multiline hint wraps instead of cutting off', (tester) async {
    final hint = await _hintText(tester, multiline: true);

    expect(hint.maxLines, 3);
  });

  testWidgets('a single-line hint stays on one line', (tester) async {
    final hint = await _hintText(tester, multiline: false);

    expect(hint.maxLines, 1);
  });
}
