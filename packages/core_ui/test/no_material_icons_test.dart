import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Walks up from the test's working directory to the repo root (marked by
/// the workspace `pubspec.yaml`, `name: mirador_workspace`) — same approach as
/// `ck_icons_test.dart`/`ck_icons_mapping_coverage_test.dart` (`flutter
/// test` runs with cwd == the package dir).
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

/// Directory names that are never a real source package, wherever they
/// appear in the path — build output and tool caches, not code. Same list
/// as `ck_icons_mapping_coverage_test.dart`'s `_isExcludedPackageDir`.
const _excludedPathSegments = {'.dart_tool', 'build'};

bool _isExcludedPackageDir(Directory dir) {
  final segments = dir.uri.pathSegments;
  return segments.any(_excludedPathSegments.contains);
}

/// Every package under `packages/`, at ANY depth (mirrors
/// `ck_icons_mapping_coverage_test.dart`'s `_discoverPackageDirs` — the
/// monorepo nests feature packages one level deeper than the rest,
/// `packages/features/<name>`, so a one-level scan silently misses them).
List<Directory> _discoverPackageDirs(Directory root) {
  final packagesDir = Directory('${root.path}/packages');
  if (!packagesDir.existsSync()) return const [];
  final found = <Directory>[];
  for (final entity in packagesDir.listSync(recursive: true)) {
    if (entity is! File || entity.uri.pathSegments.last != 'pubspec.yaml') {
      continue;
    }
    final pkgDir = entity.parent;
    if (_isExcludedPackageDir(pkgDir)) continue;
    found.add(pkgDir);
  }
  found.sort((a, b) => a.path.compareTo(b.path));
  return found;
}

final _materialIconsUsage = RegExp(r'\bIcons\.[a-zA-Z0-9_]+');

/// `file:line: <matched text>` for every Material `Icons` member reference
/// under `dir`.
List<String> _findMaterialIconUsages(Directory dir, List<int> filesScanned) {
  final hits = <String>[];
  if (!dir.existsSync()) return hits;
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    filesScanned[0]++;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      for (final match in _materialIconsUsage.allMatches(lines[i])) {
        hits.add('${entity.path}:${i + 1}: ${match.group(0)}');
      }
    }
  }
  return hits;
}

void main() {
  test('no reference to the Flutter Material Icons class remains anywhere in '
      'lib/ or test/ — every icon must come from CkIcons '
      '(tool/icons/mapping.json is the source of truth)', () {
    final root = _repoRoot();
    final dirs = <Directory>[
      Directory('${root.path}/lib'),
      Directory('${root.path}/test'),
      for (final pkg in _discoverPackageDirs(root)) ...[
        Directory('${pkg.path}/lib'),
        Directory('${pkg.path}/test'),
      ],
    ];

    // A scan that reads nothing must fail, not pass vacuously.
    final packages = _discoverPackageDirs(root);
    expect(packages, isNotEmpty, reason: 'no package found under packages/');
    final filesScanned = [0];
    final hits = <String>[];
    for (final dir in dirs) {
      hits.addAll(_findMaterialIconUsages(dir, filesScanned));
    }
    expect(
      filesScanned[0],
      greaterThan(0),
      reason: 'the Material Icons guard scanned no .dart file',
    );

    expect(
      hits,
      isEmpty,
      reason:
          'Flutter Material Icons references found — rename each to the '
          'CkIcons member tool/icons/mapping.json assigns:\n'
          '${hits.join('\n')}',
    );
  });
}
