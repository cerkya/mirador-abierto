import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/mercado_copy.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../compartir/fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fake_mercado_api.dart';

void main() {
  late FakeMercadoApi api;
  late FakeSpeaker speaker;
  late RecordingCardSharer sharer;

  setUp(() => api = FakeMercadoApi());

  Future<void> pumpMercado(
    WidgetTester tester,
    DateTime ahora, {
    bool autoRead = false,
  }) async {
    SharedPreferences.setMockInitialValues({'mirador.auto_read': autoRead});
    final settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    speaker = FakeSpeaker();
    sharer = RecordingCardSharer();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: fakeFeatures(mercado: api, now: () => ahora),
        cardSharer: sharer,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pumpAndSettle();
  }

  testWidgets('shows prices per libra with the weekend label', (tester) async {
    api.onBoletin = () async => boletinDel('2026-11-27');
    await pumpMercado(tester, DateTime(2026, 11, 28, 9));

    expect(find.text('Mercado'), findsWidgets);
    expect(
      find.text(
        'Precio del viernes 27 de nov. Corabastos no publica los fines de semana ni festivos.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tomate milano'), findsOneWidget);
    expect(find.text(r'$2.000 a $2.250 la libra'), findsOneWidget);
    expect(find.text('▼ Bajó'), findsOneWidget);
    expect(
      find.text(r'$15.000 por 30 unidades', skipOffstage: false),
      findsOneWidget,
    );
  });

  testWidgets('tags say the change in words and glyph, in status colours', (
    tester,
  ) async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    await pumpMercado(tester, DateTime(2026, 11, 30, 15));
    final context = tester.element(find.text('▼ Bajó'));
    Color? colorOf(String label) =>
        tester.widget<Text>(find.text(label)).style?.color;
    expect(colorOf('▼ Bajó'), context.mirador.statusGreen);
    expect(colorOf('▲ Subió'), context.mirador.statusRed);
    expect(colorOf('= Igual'), isNot(context.mirador.statusGreen));
    expect(find.text('Sin cambio'), findsNothing);
  });

  testWidgets('the search field filters the list and shows the footnote', (
    tester,
  ) async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    await pumpMercado(tester, DateTime(2026, 11, 30, 15));
    expect(find.text('Buscar un producto'), findsWidgets);
    expect(
      find.text(
        'Precio por libra en Corabastos (mayorista). '
        'En la tienda suele ser más caro.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'huevo');
    await tester.pumpAndSettle();
    expect(find.text('Huevo rojo aa'), findsOneWidget);
    expect(find.text('Tomate milano'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No encontramos “zzz” en el boletín.'), findsOneWidget);
  });

  testWidgets('shares a price as a picture card with its bulletin date', (
    tester,
  ) async {
    api.onBoletin = () async => boletinDel('2026-11-27');
    await pumpMercado(tester, DateTime(2026, 11, 28, 9));
    await tester.tap(find.byTooltip('Compartir el precio de Tomate milano'));
    await tester.pumpAndSettle();
    final (png, text) = await shareFromSheet(tester, sharer);
    expect(png, isNotEmpty);
    expect(text, contains('Tomate milano'));
    expect(text, contains(r'$2.000 a $2.250 la libra'));
    expect(text, contains('Bajó'));
    expect(
      text,
      contains('Boletín de Corabastos, Bogotá, del viernes 27 de nov.\n'),
    );
    expect(
      text.split('\n').last,
      'https://api-mirador.cerkya.com/ver/precios/2026-11-27',
    );
  });

  testWidgets('filters while typing and reads the matches aloud', (
    tester,
  ) async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    await pumpMercado(tester, DateTime(2026, 11, 30, 15));

    await tester.enterText(find.byType(TextField), 'papa');
    await tester.pumpAndSettle();
    expect(find.text('Papa pastusa'), findsOneWidget);
    expect(find.text('Tomate milano'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pump();
    expect(speaker.spoken.last, contains('Papa pastusa: 900 pesos la libra.'));
  });

  testWidgets('offline with saved prices shows them and says so', (
    tester,
  ) async {
    api.onBoletin = () async =>
        throw MercadoOffline(guardado: boletinDel('2026-11-27'));
    await pumpMercado(tester, DateTime(2026, 11, 30, 9));
    expect(find.text(mercadoGuardadoMessage), findsOneWidget);
    expect(find.text('Tomate milano'), findsOneWidget);
  });

  testWidgets('offers a retry when offline', (tester) async {
    api.onBoletin = () async => throw const MercadoOffline();
    await pumpMercado(tester, DateTime(2026, 11, 30, 15));
    expect(
      find.text('Sin internet. Revisa tu conexión e intenta otra vez.'),
      findsOneWidget,
    );

    api.onBoletin = () async => boletinDel('2026-11-30');
    await tester.tap(find.text('Intentar otra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Precios de hoy, lunes 30 de nov.'), findsOneWidget);
    expect(api.calls, 2);
  });

  testWidgets('with auto read-aloud on, reads the prices once they load', (
    tester,
  ) async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    await pumpMercado(tester, DateTime(2026, 11, 30, 15), autoRead: true);
    expect(
      speaker.spoken.last,
      'Precios de Corabastos. Precios de hoy, lunes 30 de nov. '
      'Escribe un producto para oír su precio.',
    );
  });
}
