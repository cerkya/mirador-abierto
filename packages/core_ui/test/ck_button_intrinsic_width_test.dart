import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<Size> measure(WidgetTester tester, String label) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Row(
            children: [
              CkButton(label: label, size: CkButtonSize.sm, onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    return tester.getSize(find.byType(CkButton));
  }

  testWidgets('a short label hugs its text plus the horizontal padding', (
    tester,
  ) async {
    final size = await measure(tester, 'Ver');
    final text = tester.getSize(find.text('Ver'));
    expect(size.width, text.width + 28);
  });

  testWidgets('a long label hugs its text plus the horizontal padding', (
    tester,
  ) async {
    final size = await measure(tester, 'Completar mi perfil');
    final text = tester.getSize(find.text('Completar mi perfil'));
    expect(size.width, text.width + 28);
  });
}
