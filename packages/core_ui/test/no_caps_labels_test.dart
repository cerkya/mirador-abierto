import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _upperCase = RegExp(r'\.toUpperCase\(\)');
final _initial = RegExp(r'\[0\]\.toUpperCase\(\)');

void main() {
  test('core_ui labels stay sentence case: no toUpperCase outside initials, '
      'use CkTextStyles.sectionLabel (caps only for status chips via '
      'CkTextStyles.overline)', () {
    final dir = Directory('lib');
    expect(dir.existsSync(), isTrue, reason: 'run from packages/core_ui');
    var scanned = 0;
    final hits = <String>[];
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('/l10n/')) continue;
      scanned++;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (_upperCase.hasMatch(lines[i]) && !_initial.hasMatch(lines[i])) {
          hits.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(scanned, greaterThan(0));
    expect(hits, isEmpty, reason: hits.join('\n'));
  });
}
