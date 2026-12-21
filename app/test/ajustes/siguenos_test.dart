import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  late List<Uri> opened;

  const links = {
    'X': 'https://x.com/cerkyaapp',
    'Instagram': 'https://instagram.com/cerkyaapp',
    'TikTok': 'https://www.tiktok.com/@cerkyaapp',
    'Threads': 'https://www.threads.net/@cerkyaapp',
    'YouTube': 'https://www.youtube.com/@cerkyaapp',
    'LinkedIn': 'https://www.linkedin.com/company/cerkyaapp',
    'Colabora con el código': 'https://github.com/cerkya/mirador-abierto',
  };

  final scrollable = find
      .descendant(
        of: find.byKey(const ValueKey('screen-ajustes')),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> openAjustes(WidgetTester tester, {bool opens = true}) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    opened = [];
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        openUrl: (url) async {
          opened.add(url);
          return opens;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();
  }

  testWidgets('each follow and collaborate row opens its page', (tester) async {
    await openAjustes(tester);
    await tester.scrollUntilVisible(
      find.text('Colabora o síguenos'),
      200,
      scrollable: scrollable,
    );
    for (final MapEntry(key: title, value: url) in links.entries) {
      await tester.scrollUntilVisible(
        find.text(title),
        200,
        scrollable: scrollable,
      );
      opened.clear();
      await tester.tap(find.text(title));
      await tester.pumpAndSettle();
      expect(opened.map((u) => u.toString()).toList(), [url], reason: title);
    }
  });

  testWidgets('says so when a page cannot open', (tester) async {
    await openAjustes(tester, opens: false);
    await tester.scrollUntilVisible(
      find.text('Instagram'),
      200,
      scrollable: scrollable,
    );
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    expect(find.text('No pudimos abrir la página.'), findsOneWidget);
  });

  testWidgets('no longer offers the testers WhatsApp line', (tester) async {
    await openAjustes(tester);
    await tester.scrollUntilVisible(
      find.text('Política de privacidad'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Quiero ayudar a probar'), findsNothing);
    expect(find.textContaining('Es voluntario'), findsNothing);
  });
}
