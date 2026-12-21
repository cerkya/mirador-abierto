import 'dart:io';

import 'package:core_ui/core_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Walks up from the test's working directory to the repo root (marked by
/// the workspace `pubspec.yaml`, `name: mirador_workspace`), the same way the repo
/// itself is structured (`flutter test` runs with cwd == the package dir).
Directory _repoRoot() {
  var dir = Directory.current;
  for (var i = 0; i < 6; i++) {
    final pubspec = File('${dir.path}/pubspec.yaml');
    if (pubspec.existsSync() &&
        pubspec.readAsStringSync().contains('name: mirador_workspace')) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  throw StateError(
    'Could not find the repo root (workspace pubspec.yaml) walking up from '
    '${Directory.current.path}',
  );
}

void main() {
  group('CkIcons', () {
    test('every member has fontFamily CkIcons and fontPackage core_ui', () {
      expect(CkIcons.all, isNotEmpty);
      for (final entry in CkIcons.all.entries) {
        expect(
          entry.value.fontFamily,
          'CkIcons',
          reason: '${entry.key} has the wrong fontFamily',
        );
        expect(
          entry.value.fontPackage,
          'core_ui',
          reason: '${entry.key} has the wrong fontPackage',
        );
      }
    });

    test('every member has a unique codepoint in the Private Use Area', () {
      final seen = <int>{};
      for (final entry in CkIcons.all.entries) {
        final cp = entry.value.codePoint;
        expect(
          cp,
          inInclusiveRange(0xE000, 0xF8FF),
          reason:
              '${entry.key} codepoint 0x${cp.toRadixString(16)} is '
              'outside the Private Use Area',
        );
        expect(
          seen.add(cp),
          isTrue,
          reason: '${entry.key} reuses codepoint 0x${cp.toRadixString(16)}',
        );
      }
    });

    test('codepoints are unique and start from U+E000', () {
      final codepoints = CkIcons.all.values.map((i) => i.codePoint).toList()
        ..sort();
      expect(codepoints.first, greaterThanOrEqualTo(0xE000));
      expect(codepoints.toSet(), hasLength(codepoints.length));
    });

    test('filled and unfilled states have distinct glyphs, not just distinct '
        'names collapsed onto the same codepoint', () {
      // Hugeicons free has no filled variant, so a collapsed mapping
      // entry (one Hugeicons body shared by two `ck` members) would still
      // produce two *names* with the same codepoint — passing every other
      // check in this file while rendering identically. These pairs
      // specifically encode a selected/checked vs. unselected/unchecked
      // state at real call sites (report_sheet.dart, rating pickers), so
      // color alone carrying the state is a WCAG 1.4.1 failure. See
      // tool/icons/README.md "Filled and composed glyphs".
      expect(
        CkIcons.starFilled.codePoint,
        isNot(CkIcons.star.codePoint),
        reason:
            'starFilled (selected/filled rating) must render '
            'differently from star (unselected/outline)',
      );
      expect(
        CkIcons.radioButtonChecked.codePoint,
        isNot(CkIcons.radioButtonUnchecked.codePoint),
        reason:
            'radioButtonChecked must render differently from '
            'radioButtonUnchecked',
      );
    });

    test('the font asset is declared in pubspec.yaml and exists on disk', () {
      final root = _repoRoot();
      final pubspecFile = File('${root.path}/packages/core_ui/pubspec.yaml');
      expect(pubspecFile.existsSync(), isTrue);
      final pubspecText = pubspecFile.readAsStringSync();

      // Deliberately a plain string check, not a YAML parse: this file's
      // `fonts:` block format is fixed by us (see `packages/core_ui/pubspec.yaml`
      // — family/asset entries following the existing PlusJakartaSans/Poppins
      // pattern), so a regex keeps this test dependency-free.
      expect(
        pubspecText,
        contains('family: CkIcons'),
        reason: 'core_ui pubspec.yaml does not declare a CkIcons font family',
      );
      final assetMatch = RegExp(
        r'family:\s*CkIcons[\s\S]*?asset:\s*(assets/fonts/CkIcons\.ttf)',
      ).firstMatch(pubspecText);
      expect(
        assetMatch,
        isNotNull,
        reason:
            'core_ui pubspec.yaml CkIcons family does not point at '
            'assets/fonts/CkIcons.ttf',
      );
      final assetPath = assetMatch!.group(1)!;

      final fontFile = File('${root.path}/packages/core_ui/$assetPath');
      expect(
        fontFile.existsSync(),
        isTrue,
        reason: 'declared font asset $assetPath does not exist on disk',
      );
      expect(fontFile.lengthSync(), greaterThan(0));
    });
  });
}
