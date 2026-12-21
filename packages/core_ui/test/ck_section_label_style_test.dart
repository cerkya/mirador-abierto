import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sectionLabel is label-medium weight with no caps tracking', () {
    final s = CkTextStyles.sectionLabel;
    expect(s.fontWeight, CkTextStyles.labelMedium.fontWeight);
    expect(s.fontSize, CkTextStyles.labelMedium.fontSize);
    expect(s.letterSpacing ?? 0, 0);
  });

  test('overline keeps the tracked caps style for status chips', () {
    expect(CkTextStyles.overline.letterSpacing, 0.6);
    expect(CkTextStyles.overline.fontSize, 10);
  });

  testWidgets('a section label renders its text as written', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Text('Saldo a favor', style: CkTextStyles.sectionLabel),
      ),
    );
    expect(find.text('Saldo a favor'), findsOneWidget);
    final text = tester.widget<Text>(find.text('Saldo a favor'));
    expect(text.style?.letterSpacing ?? 0, 0);
  });
}
