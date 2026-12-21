import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/text_contrast.dart';

void main() {
  testWidgets('reports low-contrast text and icons, and only those', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          backgroundColor: Colors.white,
          body: Column(
            children: [
              const Text(
                'Hola',
                style: TextStyle(fontSize: 14, color: CkColors.ink400),
              ),
              const Text(
                'Bien',
                style: TextStyle(fontSize: 14, color: CkColors.navy),
              ),
              Semantics(
                label: 'Tres sin leer',
                excludeSemantics: true,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: CkColors.blue,
                    shape: BoxShape.circle,
                  ),
                  child: const Text(
                    '3',
                    style: TextStyle(fontSize: 11, color: Colors.white),
                  ),
                ),
              ),
              const Icon(CkIcons.info, size: 20, color: CkColors.ink200),
              const Icon(CkIcons.info, size: 20, color: CkColors.blue),
            ],
          ),
        ),
      ),
    );

    expect(await textContrastFailures(tester), [
      '"Hola" #8a94a6 on #ffffff: 3.06 < 4.5 at 14.0px',
      '"3" #ffffff on #2d8cff: 3.33 < 4.5 at 11.0px',
      'icon #d5dde8 on #ffffff: 1.37 < 3.0 at 20.0px',
    ]);
  });
}
