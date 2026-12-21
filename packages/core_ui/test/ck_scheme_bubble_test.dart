import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CkScheme own-bubble tokens', () {
    test('light uses navy with no border', () {
      expect(CkScheme.light.bubbleMine, const Color(0xFF081B3A));
      expect(CkScheme.light.bubbleMineBorder, Colors.transparent);
    });

    test(
      'dark lifts the fill and adds the same border the peer bubble uses',
      () {
        expect(CkScheme.dark.bubbleMine, const Color(0xFF15294A));
        expect(CkScheme.dark.bubbleMineBorder, CkScheme.dark.border);
      },
    );
  });
}
