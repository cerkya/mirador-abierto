import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/aviso_medico.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  late List<Uri> opened;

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
    await tester.scrollUntilVisible(
      find.text('Política de privacidad'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-ajustes')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }

  testWidgets('Política de privacidad opens the Mirador privacy page', (
    tester,
  ) async {
    await openAjustes(tester);
    expect(find.text('Acerca de Mirador'), findsOneWidget);
    await tester.tap(find.text('Política de privacidad'));
    await tester.pumpAndSettle();
    expect(opened.map((u) => u.toString()).toList(), [
      'https://api-mirador.cerkya.com/privacidad',
    ]);
  });

  testWidgets('says so when the privacy page cannot open', (tester) async {
    await openAjustes(tester, opens: false);
    await tester.tap(find.text('Política de privacidad'));
    await tester.pumpAndSettle();
    expect(find.text('No pudimos abrir la página.'), findsOneWidget);
  });

  testWidgets('states that Mirador is not a government app', (tester) async {
    await openAjustes(tester);
    await tester.scrollUntilVisible(
      find.textContaining('No es una aplicación del Estado colombiano'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-ajustes')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      find.textContaining('No es una aplicación del Estado colombiano'),
      findsOneWidget,
    );
    expect(
      find.textContaining('cada pantalla muestra su fuente y su fecha'),
      findsOneWidget,
    );
  });

  testWidgets('carries the medical disclaimer', (tester) async {
    await openAjustes(tester);
    await tester.scrollUntilVisible(
      find.text(avisoMedicoText),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-ajustes')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text(avisoMedicoText), findsOneWidget);
  });
}
