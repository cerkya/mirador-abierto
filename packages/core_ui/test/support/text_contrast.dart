import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contrast.dart';

/// Every painted text run and icon whose colour does not clear WCAG against
/// the colour painted around it. Unlike `textContrastGuideline`, it reads the
/// render tree, so text inside a merged or relabelled semantics node counts.
Future<List<String>> textContrastFailures(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final ratio = view.flutterView.devicePixelRatio;
  late final _Pixels pixels;
  await tester.binding.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 1 / ratio);
    final bytes = await image.toByteData();
    pixels = _Pixels(bytes!, image.width, image.height);
    image.dispose();
  });

  final failures = <String>{};
  void visit(RenderObject node) {
    if (node is RenderParagraph && node.hasSize && !node.size.isEmpty) {
      final rect = MatrixUtils.transformRect(
        node.getTransformTo(null),
        Offset.zero & node.size,
      );
      if (_isOnTop(tester, view, node, rect.center)) {
        final runs = _runs(node.text, const TextStyle()).toList();
        final background = pixels.dominantAround(rect, {
          for (final run in runs) run.color,
        });
        if (background != null) {
          for (final run in runs) {
            final failure = run.failureOn(background, node.textScaler);
            if (failure != null) failures.add(failure);
          }
        }
      }
    }
    node.visitChildren(visit);
  }

  visit(view);
  return failures.toList();
}

bool _isOnTop(
  WidgetTester tester,
  RenderView view,
  RenderParagraph node,
  Offset position,
) {
  if (!(Offset.zero & view.size).contains(position)) return false;
  final result = HitTestResult();
  tester.binding.hitTestInView(result, position, view.flutterView.viewId);
  return result.path.any((entry) => entry.target == node);
}

Iterable<_Run> _runs(InlineSpan span, TextStyle inherited) sync* {
  if (span is! TextSpan) return;
  final style = inherited.merge(span.style);
  final text = span.text ?? '';
  final color = style.color;
  if (text.trim().isNotEmpty && color != null) {
    yield _Run(text, color, style.fontSize ?? 14, style.fontWeight);
  }
  for (final child in span.children ?? const <InlineSpan>[]) {
    yield* _runs(child, style);
  }
}

class _Run {
  const _Run(this.text, this.color, this.fontSize, this.weight);

  final String text;
  final Color color;
  final double fontSize;
  final FontWeight? weight;

  bool get _isIcon =>
      text.runes.every((rune) => rune >= 0xE000 && rune <= 0xF8FF) ||
      text.runes.every((rune) => rune >= 0xF0000);

  String? failureOn(Color background, TextScaler scaler) {
    final scaled = scaler.scale(fontSize);
    final bold = (weight ?? FontWeight.normal).value >= FontWeight.bold.value;
    final large = scaled >= 18 || (bold && scaled >= 14);
    final role = _isIcon || large ? ContrastRole.graphic : ContrastRole.text;
    final painted = Color.alphaBlend(color, background);
    final ratio = contrastRatio(painted, background);
    if (ratio >= role.minimum) return null;
    final label = _isIcon ? 'icon' : '"$text"';
    return '$label ${_hex(painted)} on ${_hex(background)}: '
        '${ratio.toStringAsFixed(2)} < ${role.minimum} '
        'at ${scaled.toStringAsFixed(1)}px';
  }
}

String _hex(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

class _Pixels {
  const _Pixels(this.bytes, this.width, this.height);

  final ByteData bytes;
  final int width;
  final int height;

  Color? dominantAround(Rect rect, Set<Color> textColors) {
    final area = rect.inflate(2);
    final ink = {
      for (final color in textColors) color.toARGB32() << 8 & 0xFFFFFF00 | 0xFF,
    };
    final counts = <int, int>{};
    for (var y = area.top.round(); y <= area.bottom.round(); y++) {
      for (var x = area.left.round(); x <= area.right.round(); x++) {
        if (x < 0 || y < 0 || x >= width || y >= height) continue;
        final rgba = bytes.getUint32((y * width + x) * 4);
        if (ink.contains(rgba)) continue;
        counts[rgba] = (counts[rgba] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;
    final rgba = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return Color.fromARGB(
      255,
      rgba.key >> 24 & 0xFF,
      rgba.key >> 16 & 0xFF,
      rgba.key >> 8 & 0xFF,
    );
  }
}
