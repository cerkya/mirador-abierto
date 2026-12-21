import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a skeleton list in a short box does not overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(height: 120, child: CkSkeletonList(count: 5)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
