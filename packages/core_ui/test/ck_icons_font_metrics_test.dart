import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Reads just enough of a TrueType file to compare each glyph's outline
/// `xMin` (glyf header) with its left side bearing (hmtx).
class _Ttf {
  _Ttf(this._data);

  final ByteData _data;

  int _table(String tag) {
    final numTables = _data.getUint16(4);
    for (var i = 0; i < numTables; i++) {
      final record = 12 + i * 16;
      final name = String.fromCharCodes([
        for (var j = 0; j < 4; j++) _data.getUint8(record + j),
      ]);
      if (name == tag) return _data.getUint32(record + 8);
    }
    throw StateError('table $tag not found');
  }

  int get numGlyphs => _data.getUint16(_table('maxp') + 4);

  /// `(lsb, xMin)` per glyph, skipping empty glyphs (no outline, no xMin).
  List<({int glyph, int lsb, int xMin})> sideBearings() {
    final head = _table('head');
    final longLoca = _data.getInt16(head + 50) == 1;
    final loca = _table('loca');
    final glyf = _table('glyf');
    final hmtx = _table('hmtx');
    final numberOfHMetrics = _data.getUint16(_table('hhea') + 34);

    int locaAt(int i) => longLoca
        ? _data.getUint32(loca + i * 4)
        : _data.getUint16(loca + i * 2) * 2;

    int lsbAt(int i) => i < numberOfHMetrics
        ? _data.getInt16(hmtx + i * 4 + 2)
        : _data.getInt16(
            hmtx + numberOfHMetrics * 4 + (i - numberOfHMetrics) * 2,
          );

    return [
      for (var i = 0; i < numGlyphs; i++)
        if (locaAt(i + 1) > locaAt(i))
          (glyph: i, lsb: lsbAt(i), xMin: _data.getInt16(glyf + locaAt(i) + 2)),
    ];
  }
}

void main() {
  // Regression: the generator wrote every left side bearing as 0 while the
  // outlines start at x = 51..344. FreeType (Android, Flutter tests) draws the
  // glyf coordinates as-is, so nothing showed there, but CoreText (iOS, and
  // a design tool in a browser on macOS) places the outline by the bearing:
  // every icon rendered shifted LEFT by its own xMin, 1.6–3.2dp for the dock
  // icons at 24dp. A consistent font has lsb == xMin for every glyph.
  test('every CkIcons glyph has a left side bearing equal to its xMin', () {
    final bytes = File('assets/fonts/CkIcons.ttf').readAsBytesSync();
    final ttf = _Ttf(ByteData.sublistView(bytes));
    final glyphs = ttf.sideBearings();

    expect(glyphs, isNotEmpty);
    final mismatched = [
      for (final g in glyphs)
        if (g.lsb != g.xMin) 'glyph ${g.glyph}: lsb ${g.lsb} vs xMin ${g.xMin}',
    ];
    expect(
      mismatched,
      isEmpty,
      reason: '${mismatched.length} glyphs, first: ${mismatched.take(3)}',
    );
  });
}
