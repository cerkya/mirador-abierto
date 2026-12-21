import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/municipio_copy.dart';
import 'package:mirador/src/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'hoy_harness.dart';

const medellin = GeoPoint(6.2499, -75.5683);
const cali = GeoPoint(3.4516, -76.532);

const _sinBus = {Movilidad.pie};

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness(
      location: FakeDeviceLocation(
        checked: LocationAccess.granted,
        position: medellin,
      ),
    );
  });

  Finder tarjeta() => find.text(municipioSugerenciaTitulo('Medellín'));

  Future<Map<String, Object>> guardado() async {
    final prefs = await SharedPreferences.getInstance();
    return {for (final k in prefs.getKeys()) k: prefs.get(k)!};
  }

  Future<void> reabrir(WidgetTester tester, Map<String, Object> saved) async {
    await tester.pumpWidget(const SizedBox());
    await h.pump(tester, movilidad: _sinBus, saved: saved);
  }

  testWidgets('without the permission there is no card and no prompt', (
    tester,
  ) async {
    h.location!.checked = LocationAccess.denied;
    await h.pump(tester, movilidad: _sinBus);
    expect(find.text(municipioSugerenciaNo), findsNothing);
    expect(h.location!.checks, 1);
    expect(h.location!.requests, 0);
    expect(h.location!.reads, 0);
  });

  testWidgets('with the permission and no town chosen, suggests the nearest', (
    tester,
  ) async {
    await h.pump(tester, movilidad: _sinBus);
    expect(tarjeta(), findsOneWidget);
    expect(
      find.text(municipioSugerenciaDetalle('Medellín, Antioquia')),
      findsOneWidget,
    );
    expect(find.text(municipioSugerenciaUsar('Medellín')), findsOneWidget);
    expect(find.text(municipioSugerenciaNo), findsOneWidget);
    expect(h.location!.requests, 0);
    expect(h.location!.reads, 1);
  });

  testWidgets('accepting saves the town and hides the card', (tester) async {
    await h.pump(tester, movilidad: _sinBus);
    await tapText(tester, municipioSugerenciaUsar('Medellín'));
    expect(tarjeta(), findsNothing);
    expect(h.settings.state.municipioElegido?.codigo, '05001');
    expect(
      (await SharedPreferences.getInstance()).getStringList(
        'mirador.municipio',
      ),
      ['05001', 'Medellín', 'Antioquia', 'Medellín'],
    );
  });

  testWidgets('a dismissed town is not suggested again, a new one is', (
    tester,
  ) async {
    await h.pump(tester, movilidad: _sinBus);
    await tapText(tester, municipioSugerenciaNo);
    expect(tarjeta(), findsNothing);
    expect(h.settings.state.municipioElegido, isNull);

    final antes = await guardado();
    await reabrir(tester, antes);
    expect(tarjeta(), findsNothing);
    expect(find.text(municipioSugerenciaNo), findsNothing);
    expect(h.location!.reads, 2);

    h.location!.position = cali;
    await reabrir(tester, antes);
    expect(find.text(municipioSugerenciaTitulo('Cali')), findsOneWidget);
  });

  testWidgets('no card when the chosen town is the nearest', (tester) async {
    await h.pump(
      tester,
      movilidad: _sinBus,
      saved: {
        'mirador.municipio': ['05001', 'Medellín', 'Antioquia', 'Medellín'],
      },
    );
    expect(find.text(municipioSugerenciaNo), findsNothing);
  });

  testWidgets('a chosen town far away gets the nearest suggested', (
    tester,
  ) async {
    await h.pump(
      tester,
      movilidad: _sinBus,
      saved: {
        'mirador.municipio': [
          '76001',
          'Santiago de Cali',
          'Valle del Cauca',
          'Cali',
        ],
      },
    );
    expect(tarjeta(), findsOneWidget);
  });

  testWidgets('no fix in time shows nothing', (tester) async {
    h.location!.position = null;
    await h.pump(tester, movilidad: _sinBus);
    expect(find.text(municipioSugerenciaNo), findsNothing);
    expect(h.location!.requests, 0);
  });

  testWidgets('the picker offers the nearest town and reads once', (
    tester,
  ) async {
    await h.pump(tester, movilidad: _sinBus);
    await tester.tap(find.byKey(const ValueKey('tab-Ajustes')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(municipioTitle));
    await tester.pumpAndSettle();
    expect(find.text(municipioCercaTitle), findsOneWidget);
    await tester.tap(find.text('Medellín, Antioquia'));
    await tester.pumpAndSettle();
    expect(h.settings.state.municipioElegido?.codigo, '05001');
    expect(h.location!.reads, 1);
    expect(h.location!.requests, 0);
  });
}
