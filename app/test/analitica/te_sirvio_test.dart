import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/analitica/analitica_cubit.dart';
import 'package:mirador/src/analitica/te_sirvio.dart';

import 'fakes.dart';

void main() {
  late RecordingSdk sdk;
  late ConsentGatedAnalyticsService analytics;

  Future<void> pump(
    WidgetTester tester, {
    required bool granted,
    bool enabled = true,
    String pantalla = 'empresa',
  }) async {
    sdk = RecordingSdk(enabled: enabled);
    analytics = ConsentGatedAnalyticsService(sdk, MemoryPrefs());
    await analytics.init();
    if (granted) await analytics.grant();
    final cubit = AnaliticaCubit(analytics);
    addTearDown(cubit.close);
    await tester.pumpWidget(
      RepositoryProvider<IAnalyticsService>.value(
        value: analytics,
        child: BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            home: Scaffold(body: TeSirvio(pantalla: pantalla)),
          ),
        ),
      ),
    );
  }

  testWidgets('shows nothing while analytics is off', (tester) async {
    await pump(tester, granted: false);
    expect(find.text('¿Te sirvió?'), findsNothing);
    expect(find.text('Sí'), findsNothing);
    expect(find.text('No'), findsNothing);
  });

  testWidgets('shows nothing when this build has no analytics', (tester) async {
    await pump(tester, granted: true, enabled: false);
    expect(find.text('¿Te sirvió?'), findsNothing);
  });

  testWidgets('asks when analytics is on', (tester) async {
    await pump(tester, granted: true);
    expect(find.text('¿Te sirvió?'), findsOneWidget);
    expect(find.text('Sí'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    expect(sdk.events.where((e) => e.$1 == 'te_sirvio'), isEmpty);
  });

  for (final (label, respuesta) in [('Sí', 'si'), ('No', 'no')]) {
    testWidgets('tapping $label captures one event and says thanks', (
      tester,
    ) async {
      await pump(tester, granted: true);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      final events = sdk.events.where((e) => e.$1 == 'te_sirvio').toList();
      expect(events, hasLength(1));
      expect(events.single.$2, {'pantalla': 'empresa', 'respuesta': respuesta});
      expect(find.text('Gracias por contarnos.'), findsOneWidget);
      expect(find.text('¿Te sirvió?'), findsNothing);
      expect(find.text('Sí'), findsNothing);
      expect(find.text('No'), findsNothing);
    });
  }

  for (final pantalla in ['medicina', 'clinica']) {
    testWidgets('the $pantalla screen name travels with the answer', (
      tester,
    ) async {
      await pump(tester, granted: true, pantalla: pantalla);
      await tester.tap(find.text('Sí'));
      await tester.pumpAndSettle();
      expect(sdk.events.single.$2, {'pantalla': pantalla, 'respuesta': 'si'});
    });
  }

  testWidgets('turning analytics off hides the thanks too', (tester) async {
    await pump(tester, granted: true);
    await tester.tap(find.text('Sí'));
    await tester.pumpAndSettle();
    await analytics.deny();
    await tester.pumpAndSettle();
    expect(find.text('Gracias por contarnos.'), findsNothing);
  });
}
