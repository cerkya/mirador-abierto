import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_theme.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shell/fakes.dart';
import 'support/mirador_test_app.dart';

void main() {
  testWidgets('the app is titled Mirador and wears the tokens themes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(settings: settings, speaker: FakeSpeaker()),
    );
    await tester.pumpAndSettle();
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'Mirador');
    expect(app.theme!.extension<CkScheme>(), MiradorTheme.lightScheme);
    expect(app.darkTheme!.extension<CkScheme>(), MiradorTheme.darkScheme);
    expect(app.theme!.extension<MiradorTokens>(), MiradorTokens.light);
    expect(app.darkTheme!.extension<MiradorTokens>(), MiradorTokens.dark);
    expect(find.bySemanticsLabel('Mirador, inicio'), findsOneWidget);
  });
}
