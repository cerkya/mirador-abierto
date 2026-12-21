import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a chip is at least 44dp high', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Center(
            child: CkChip(label: 'Hoy', onTap: () {}),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(CkChip)).height, 44);
  });
}
