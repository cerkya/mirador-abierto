import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
    theme: CkTheme.light,
    home: Scaffold(body: Center(child: child)),
  );

  testWidgets('labelChild replaces the visible text with the label style', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        CkButton(
          label: r'Pagar $180.000',
          labelChild: const Text('custom'),
          onPressed: () {},
        ),
      ),
    );

    expect(find.text('custom'), findsOneWidget);
    expect(find.text(r'Pagar $180.000'), findsNothing);
    final style = DefaultTextStyle.of(
      tester.element(find.text('custom')),
    ).style;
    expect(style.fontWeight, CkTextStyles.labelLarge.fontWeight);
  });

  testWidgets('screen readers still hear label once', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      host(
        CkButton(
          label: r'Pagar $180.000',
          labelChild: const Text('custom'),
          onPressed: () {},
        ),
      ),
    );

    final node = tester.getSemantics(find.byType(CkButton));
    expect(node.label, r'Pagar $180.000');
    handle.dispose();
  });

  testWidgets('without labelChild the label text renders as before', (
    tester,
  ) async {
    await tester.pumpWidget(host(CkButton(label: 'Pagar', onPressed: () {})));

    expect(find.text('Pagar'), findsOneWidget);
  });
}
