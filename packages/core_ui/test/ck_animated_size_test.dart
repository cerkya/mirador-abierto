import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget subject(double height, {required bool reduceMotion}) => MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: CkAnimatedSize(child: SizedBox(width: 100, height: height)),
      ),
    ),
  );

  testWidgets('animates to the new child size', (tester) async {
    await tester.pumpWidget(subject(40, reduceMotion: false));
    await tester.pumpWidget(subject(80, reduceMotion: false));
    await tester.pump(CkMotion.base ~/ 2);

    final midway = tester.getSize(find.byType(CkAnimatedSize)).height;
    expect(midway, greaterThan(40));
    expect(midway, lessThan(80));

    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(CkAnimatedSize)).height, 80);
  });

  testWidgets('resizes at once under reduced motion', (tester) async {
    await tester.pumpWidget(subject(40, reduceMotion: true));
    await tester.pumpWidget(subject(80, reduceMotion: true));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(CkAnimatedSize)).height, 80);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
