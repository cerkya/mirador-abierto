import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late RecordingSdk sdk;
  late MemoryPrefs prefs;

  Future<void> pumpApp(WidgetTester tester, {bool enabled = true}) async {
    SharedPreferences.setMockInitialValues({
      'mirador.install_number': 'K7QP-3M9X',
    });
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    sdk = RecordingSdk(enabled: enabled);
    prefs = MemoryPrefs();
    final analytics = ConsentGatedAnalyticsService(sdk, prefs);
    await analytics.init();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: FakeSpeaker(),
        analytics: analytics,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAjustes(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();
  }

  Finder sendSwitch() => find.descendant(
    of: find.ancestor(
      of: find.text('Ayudar a mejorar Mirador'),
      matching: find.byType(ListTile),
    ),
    matching: find.byType(CkSwitch),
  );

  Future<void> revealSwitch(WidgetTester tester) => tester.scrollUntilVisible(
    find.text('Ayudar a mejorar Mirador'),
    200,
    scrollable: find
        .descendant(
          of: find.byKey(const ValueKey('screen-ajustes')),
          matching: find.byType(Scrollable),
        )
        .first,
  );

  testWidgets('Ajustes offers the switch off, and nothing is sent', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    await openAjustes(tester);
    await revealSwitch(tester);
    expect(tester.widget<CkSwitch>(sendSwitch()).value, isFalse);
    expect(
      find.textContaining('Está apagado hasta que lo actives'),
      findsOneWidget,
    );
    expect(sdk.calls, isEmpty);
    expect(sdk.events, isEmpty);
  });

  testWidgets('turning it on saves the yes and sends the tabs opened', (
    tester,
  ) async {
    await pumpApp(tester);
    await openAjustes(tester);
    await revealSwitch(tester);
    await tester.tap(find.text('Ayudar a mejorar Mirador'));
    await tester.pumpAndSettle();
    expect(tester.widget<CkSwitch>(sendSwitch()).value, isTrue);
    expect(prefs.values['cerkya_consent_analytics'], 'granted');

    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(sdk.events.map((e) => e.$1), ['tab_opened']);
    expect(sdk.events.single.$2, {'tab': 'revisar'});
  });

  testWidgets('turning it off saves the no and stops sending', (tester) async {
    await pumpApp(tester);
    await openAjustes(tester);
    await revealSwitch(tester);
    await tester.tap(find.text('Ayudar a mejorar Mirador'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ayudar a mejorar Mirador'));
    await tester.pumpAndSettle();
    expect(tester.widget<CkSwitch>(sendSwitch()).value, isFalse);
    expect(prefs.values['cerkya_consent_analytics'], 'denied');
    expect(sdk.calls, ['init', 'optIn', 'reset', 'optOut']);

    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    expect(sdk.events, isEmpty);
  });

  testWidgets('a build without PostHog shows no switch', (tester) async {
    await pumpApp(tester, enabled: false);
    await openAjustes(tester);
    expect(find.text('Ayudar a mejorar Mirador'), findsNothing);
  });
}
