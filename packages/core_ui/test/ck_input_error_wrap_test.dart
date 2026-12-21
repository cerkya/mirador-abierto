import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// an error under a field was capped at Material's default single line,
/// so a long message lost the half that tells the user
/// what to do. Errors and helpers must wrap.
void main() {
  const message =
      'No encontramos ese paradero. Revisa el nombre o el código y vuelve '
      'a buscarlo cuando quieras.';

  Future<void> pumpAtPhoneWidth(WidgetTester tester, Widget field) async {
    // The test font draws every glyph as a square, about twice as wide as
    // Roboto, so this width lays the message out in as many lines as the
    // 360dp Samsung SM-A075M from the QA pass does with the real font.
    await tester.binding.setSurfaceSize(const Size(600, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: CkTheme.light,
        home: Scaffold(
          body: Padding(padding: const EdgeInsets.all(24), child: field),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('a long error wraps instead of being ellipsized', (tester) async {
    await pumpAtPhoneWidth(
      tester,
      const CkInput(label: 'Paradero', error: message),
    );

    final paragraph = tester.renderObject<RenderParagraph>(find.text(message));
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(paragraph.size.height, greaterThan(paragraph.preferredLineHeight));
  });

  testWidgets('a long helper wraps too', (tester) async {
    await pumpAtPhoneWidth(
      tester,
      const CkInput(label: 'Paradero', helper: message),
    );

    final paragraph = tester.renderObject<RenderParagraph>(find.text(message));
    expect(paragraph.didExceedMaxLines, isFalse);
  });
}
