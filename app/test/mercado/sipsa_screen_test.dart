import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/mercado_copy.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fake_mercado_api.dart';

void main() {
  late FakeMercadoApi corabastos;
  late FakeSipsaApi sipsa;
  late FakeSpeaker speaker;
  late SettingsCubit settings;

  final municipios = FileMunicipiosCatalog();

  Future<Municipio> m(String codigo) async =>
      (await municipios.cargar()).porCodigo(codigo)!;

  setUp(() {
    corabastos = FakeMercadoApi()
      ..onBoletin = () async => boletinDel('2026-12-07');
    sipsa = FakeSipsaApi();
    sipsa.onMercados = () async => mercadosSipsa;
    sipsa.onPrecios = (codigo) async => switch (codigo) {
      '05001' => preciosSipsa('05001', [
        'Medellín, Central Mayorista de Antioquia',
      ]),
      '15001' => preciosSipsa('15001', [
        'Tunja, Complejo de Servicios del Sur',
      ]),
      _ => null,
    };
  });

  Future<void> pumpMercado(
    WidgetTester tester,
    String codigo, {
    bool autoRead = false,
  }) async {
    SharedPreferences.setMockInitialValues({'mirador.auto_read': autoRead});
    settings = SettingsCubit(
      SettingsStore(await SharedPreferences.getInstance()),
    );
    await settings.load();
    if (codigo != Municipio.bogota.codigo) {
      await settings.setMunicipio(await m(codigo));
    }
    speaker = FakeSpeaker();
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: fakeFeatures(
          mercado: corabastos,
          sipsa: sipsa,
          now: () => DateTime(2026, 12, 8, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Mercado')));
    await tester.pumpAndSettle();
  }

  testWidgets('Bogotá keeps the Corabastos bulletin and never asks SIPSA', (
    tester,
  ) async {
    await pumpMercado(tester, '11001');
    expect(find.text('Tomate milano'), findsOneWidget);
    expect(find.textContaining('DANE - SIPSA'), findsNothing);
    expect(sipsa.mercadosCalls, 0);
    expect(sipsa.pedidos, isEmpty);
  });

  testWidgets('a market town shows its SIPSA prices per kilo', (tester) async {
    await pumpMercado(tester, '05001');
    expect(sipsa.pedidos, ['05001']);
    expect(find.text('Precios mayoristas en Medellín'), findsOneWidget);
    expect(
      find.text('Medellín, Central Mayorista de Antioquia'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Fuente: DANE - SIPSA. Medellín, Central Mayorista de Antioquia, '
        'lunes 7 de dic.',
      ),
      findsOneWidget,
    );
    expect(find.text('Cebolla junca'), findsOneWidget);
    expect(find.text(r'$1.350 el kilo'), findsOneWidget);
    expect(find.text(r'De $1.200 a $1.500 el kilo'), findsOneWidget);
    expect(find.text(r'$2.100 el kilo'), findsOneWidget);
    expect(find.textContaining('no tiene mercado mayorista'), findsNothing);
    expect(
      find.text(
        'Precio promedio por kilo en el mercado mayorista. '
        'En la tienda suele ser más caro.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    expect(find.textContaining('libra'), findsNothing);
  });

  testWidgets('a town without a market says it shows the nearest one', (
    tester,
  ) async {
    await pumpMercado(tester, '15238');
    expect(sipsa.pedidos, ['15001']);
    expect(
      find.text(
        'Duitama no tiene mercado mayorista en el SIPSA. '
        'Te mostramos Tunja, el más cercano.',
      ),
      findsOneWidget,
    );
    expect(find.text('Precios mayoristas en Tunja'), findsOneWidget);
    expect(
      find.text(
        'Fuente: DANE - SIPSA. Tunja, Complejo de Servicios del Sur, '
        'lunes 7 de dic.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('search filters the products', (tester) async {
    await pumpMercado(tester, '05001');
    await tester.enterText(find.byType(TextField), 'arracacha');
    await tester.pumpAndSettle();
    expect(find.text('Arracacha'), findsOneWidget);
    expect(find.text('Cebolla junca'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(
      find.text('No encontramos “zzz” en los precios del SIPSA.'),
      findsOneWidget,
    );
  });

  testWidgets('changing the town in Ajustes reloads Mercado', (tester) async {
    await pumpMercado(tester, '05001');
    await settings.setMunicipio(await m('15238'));
    await tester.pumpAndSettle();
    expect(sipsa.pedidos, ['05001', '15001']);
    expect(find.text('Precios mayoristas en Tunja'), findsOneWidget);

    await settings.setMunicipio(Municipio.bogota);
    await tester.pumpAndSettle();
    expect(find.text('Tomate milano'), findsOneWidget);
    expect(find.textContaining('DANE - SIPSA'), findsNothing);
  });

  testWidgets('offline with saved prices shows them and says so', (
    tester,
  ) async {
    sipsa.onMercados = () async => throw const MercadoOffline();
    sipsa.onPrecios = (_) async => throw const MercadoOffline();
    sipsa.mercadosGuardadosValue = mercadosSipsa;
    sipsa.preciosGuardadosValue['05001'] = preciosSipsa('05001', [
      'Medellín, Central Mayorista de Antioquia',
    ]);
    await pumpMercado(tester, '05001');
    expect(find.text(mercadoGuardadoMessage), findsOneWidget);
    expect(find.text('Cebolla junca'), findsOneWidget);
    expect(find.textContaining('Fuente: DANE - SIPSA.'), findsOneWidget);
  });

  testWidgets('no recent prices says so, naming the market town', (
    tester,
  ) async {
    sipsa.onPrecios = (_) async => null;
    await pumpMercado(tester, '15238');
    expect(
      find.text(
        'Duitama no tiene mercado mayorista en el SIPSA. '
        'Te mostramos Tunja, el más cercano.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'No hay precios recientes del DANE - SIPSA para Tunja. '
        'Intenta más tarde.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('offline with nothing saved offers a retry', (tester) async {
    sipsa.onMercados = () async => throw const MercadoOffline();
    await pumpMercado(tester, '05001');
    expect(find.text(mercadoOfflineMessage), findsOneWidget);
    sipsa.onMercados = () async => mercadosSipsa;
    await tester.tap(find.text('Intentar otra vez'));
    await tester.pumpAndSettle();
    expect(find.text('Cebolla junca'), findsOneWidget);
  });

  testWidgets('Escuchar reads the SIPSA screen', (tester) async {
    await pumpMercado(tester, '15238', autoRead: true);
    expect(
      speaker.spoken.last,
      startsWith(
        'Precios mayoristas en Tunja. '
        'Duitama no tiene mercado mayorista en el SIPSA. '
        'Te mostramos Tunja, el más cercano. '
        'Fuente: DANE - SIPSA. Tunja, Complejo de Servicios del Sur, '
        'lunes 7 de dic.',
      ),
    );
  });

  testWidgets('Escuchar reads the matching products per kilo', (tester) async {
    await pumpMercado(tester, '15238');
    await tester.enterText(find.byType(TextField), 'cebolla');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pump();
    expect(
      speaker.spoken.last,
      contains('Cebolla junca: 1.350 pesos el kilo.'),
    );
  });
}
