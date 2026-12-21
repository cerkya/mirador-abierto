import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';

void main() {
  late List<String> copied;

  setUp(() {
    copied = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null),
  );

  Future<void> openApoya(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    await tester.pumpWidget(
      miradorTestApp(settings: settings, speaker: FakeSpeaker()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Ajustes'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Apoya a Mirador'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('screen-ajustes')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Apoya a Mirador'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the Bre-B key and says who receives the money', (
    tester,
  ) async {
    await openApoya(tester);
    expect(find.text('@3133229643'), findsOneWidget);
    expect(find.textContaining('Bre-B'), findsWidgets);
    expect(find.textContaining('cuenta personal'), findsOneWidget);
    expect(find.textContaining('Mirador es gratis'), findsOneWidget);
  });

  testWidgets('copies the key and confirms it', (tester) async {
    await openApoya(tester);
    await tester.tap(find.text('Copiar la llave'));
    await tester.pump();
    expect(copied, ['@3133229643']);
    expect(find.text('Copiamos la llave Bre-B.'), findsOneWidget);
  });
}
