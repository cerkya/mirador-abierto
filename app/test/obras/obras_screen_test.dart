import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obra_progreso.dart';
import 'package:mirador/src/obras/obra_seguida.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/obras_copy.dart';
import 'package:mirador/src/settings/municipio.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../compartir/fakes.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import 'fakes.dart';

void main() {
  late FakeObrasApi api;
  late MemoryObrasSeguidasStore store;
  late List<Uri> abiertas;
  late FakeSpeaker speaker;
  late RecordingCardSharer sharer;

  Future<void> pumpObras(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
  }) async {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(saved);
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
        cardSharer: sharer,
        features: fakeFeatures(obras: api, seguidas: store),
        openUrl: (url) async {
          abiertas.add(url);
          return true;
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-Revisar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Obra'));
    await tester.pumpAndSettle();
  }

  Finder scrollable() => find
      .descendant(
        of: find.byKey(const ValueKey('screen-revisar')),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> reveal(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 200, scrollable: scrollable());
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> listen(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    api = FakeObrasApi();
    store = MemoryObrasSeguidasStore();
    abiertas = [];
  });

  group('the town chosen in Ajustes', () {
    const cali = {
      'mirador.municipio': [
        '76001',
        'Santiago de Cali',
        'Valle del Cauca',
        'Cali',
      ],
    };

    testWidgets('fills the town and is sent for works and money', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => [puente];
      await pumpObras(tester, saved: cali);
      await reveal(tester, find.text('Buscar obras'));
      final campo = tester.widget<TextField>(find.byType(TextField).first);
      expect(campo.controller!.text, 'Cali');
      await tester.tap(find.text('Buscar obras'));
      await tester.pumpAndSettle();
      expect(api.buscadas, [('Cali', '')]);
      expect(api.platas, ['Cali']);
    });

    testWidgets('can still be changed for another town', (tester) async {
      await pumpObras(tester, saved: cali);
      await reveal(tester, find.text('Buscar obras'));
      await tester.enterText(find.byType(TextField).first, 'Ibagué');
      await tester.tap(find.text('Buscar obras'));
      await tester.pumpAndSettle();
      expect(api.buscadas, [('Ibagué', '')]);
      expect(api.platas, ['Ibagué']);
    });

    testWidgets('follows a new choice unless the person wrote a town', (
      tester,
    ) async {
      await pumpObras(tester, saved: cali);
      final settings = tester
          .element(find.byType(TextField).first)
          .read<SettingsCubit>();
      String campo() => tester
          .widget<TextField>(find.byType(TextField).first)
          .controller!
          .text;
      await settings.setMunicipio(
        const Municipio(
          codigo: '05001',
          nombre: 'Medellín',
          departamento: 'Antioquia',
        ),
      );
      await tester.pumpAndSettle();
      expect(campo(), 'Medellín');
      await tester.enterText(find.byType(TextField).first, 'Ibagué');
      await settings.setMunicipio(Municipio.bogota);
      await tester.pumpAndSettle();
      expect(campo(), 'Ibagué');
    });

    testWidgets('with no town chosen the field starts empty, as before', (
      tester,
    ) async {
      await pumpObras(tester);
      await reveal(tester, find.text('Buscar obras'));
      final campo = tester.widget<TextField>(find.byType(TextField).first);
      expect(campo.controller!.text, isEmpty);
    });
  });

  testWidgets('finds the works of a town and follows one', (tester) async {
    api.onBuscar = (_, _) async => [puente, colegio];
    await pumpObras(tester);
    expect(find.text(obrasTitle), findsOneWidget);
    expect(find.text('Obras que sigues'), findsNothing);

    await reveal(tester, find.text('Buscar obras'));
    await tester.enterText(find.byType(TextField).first, 'Ibagué');
    await tester.enterText(find.byType(TextField).at(1), 'puente');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(api.buscadas, [('Ibagué', 'puente')]);
    await reveal(tester, find.text(obrasEncontradasMessage(2)));
    expect(find.text(obrasEncontradasMessage(2)), findsOneWidget);

    await reveal(tester, find.text(r'Vale $1.000.000. Le han pagado el 25 %.'));
    expect(find.text('Estado: En ejecución'), findsOneWidget);
    expect(find.text('Contratista: PUENTES SAS'), findsOneWidget);

    await reveal(tester, find.text('Seguir esta obra').first);
    await tester.tap(find.text('Seguir esta obra').first);
    await tester.pumpAndSettle();
    expect(store.obras, [const ObraSeguida.nueva(puente)]);

    await tester.scrollUntilVisible(
      find.text('Obras que sigues'),
      -200,
      scrollable: scrollable(),
    );
    expect(find.text('Obras que sigues'), findsOneWidget);
    await reveal(tester, find.text('Dejar de seguir').first);
    expect(find.text('Dejar de seguir'), findsWidgets);
  });

  testWidgets('opens the contract in the SECOP', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    await pumpObras(tester);
    await reveal(tester, find.text('Buscar obras'));
    await tester.enterText(find.byType(TextField).first, 'Ibagué');
    await reveal(tester, find.text('Buscar obras'));
    await tester.tap(find.text('Buscar obras'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Ver el contrato en el SECOP'));
    await tester.tap(find.text('Ver el contrato en el SECOP'));
    await tester.pump();
    expect(abiertas, [Uri.parse(puente.url!)]);
  });

  Future<void> buscarCiudad(WidgetTester tester, String ciudad) async {
    await reveal(tester, find.text('Buscar obras'));
    await tester.enterText(find.byType(TextField).first, ciudad);
    await reveal(tester, find.text('Buscar obras'));
    await tester.tap(find.text('Buscar obras'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the plata of the town above the works', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (_) async => plataIbague;
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    expect(api.platas, ['Ibagué']);
    await reveal(tester, find.text('La plata de Ibagué en 2026'));
    expect(find.text(plataResumen(plataIbague)), findsOneWidget);
    expect(find.text(plataFuenteMessage), findsOneWidget);
    await reveal(tester, find.text(plataGastoTitle));
    expect(find.text(r'Prestación de servicios · $5.000'), findsOneWidget);
    await reveal(tester, find.text(plataEntidadesTitle));
    expect(find.text(r'ALCALDIA DE IBAGUE · $9.000'), findsOneWidget);
    await reveal(tester, find.text(plataMayoresTitle));
    expect(find.text('SUMINISTRO DE ALIMENTOS ESCOLARES'), findsOneWidget);
    expect(find.text(r'$123.456.789'), findsOneWidget);
    expect(find.text('Contratista: ALIMENTOS SAS'), findsOneWidget);
    await reveal(tester, find.text(obrasEncontradasMessage(1)));
    expect(find.text(obrasEncontradasMessage(1)), findsOneWidget);
    await listen(tester);
    expect(speaker.spoken.last, contains(plataSpoken(plataIbague)));
  });

  testWidgets('shows nothing extra when no town matches', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text(obrasEncontradasMessage(1)));
    expect(find.text(plataGastoTitle), findsNothing);
    expect(find.text(plataFalloMessage), findsNothing);
    expect(find.textContaining('La plata de'), findsNothing);
  });

  testWidgets('says the plata failed and still lists the works', (
    tester,
  ) async {
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (_) async => throw const ObrasOffline();
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text(plataFalloMessage));
    expect(find.text(plataFalloMessage), findsOneWidget);
    await reveal(tester, find.text(puente.objeto));
    expect(find.text(puente.objeto), findsOneWidget);
  });

  testWidgets('searches another town from a chip', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (c) async => c == 'Ibagué' ? plataIbague : null;
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text(plataOtrasTitle));
    await reveal(tester, find.text('Ibagué rural'));
    await tester.tap(find.text('Ibagué rural'));
    await tester.pumpAndSettle();
    expect(api.buscadas.last.$1, 'Ibagué rural');
    expect(api.platas, ['Ibagué', 'Ibagué rural']);
    expect(find.text('La plata de Ibagué en 2026'), findsNothing);
  });

  testWidgets('opens a large contract in the SECOP', (tester) async {
    api.onPlata = (_) async => plataIbague;
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text('Ver el contrato en el SECOP'));
    await tester.tap(find.text('Ver el contrato en el SECOP'));
    await tester.pump();
    expect(abiertas, [Uri.parse(plataIbague.mayores.first.url!)]);
  });

  testWidgets('the plata card fits a 360 dp phone at Máxima', (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (_) async => plataIbague;
    await pumpObras(tester, saved: {'mirador.text_size': 'max'});
    await reveal(tester, find.text('Municipio'));
    await tester.enterText(find.byType(TextField).first, 'Ibagué');
    await reveal(tester, find.text('Buscar obras'));
    await tester.tap(find.text('Buscar obras'));
    await tester.pumpAndSettle();
    expect(api.platas, ['Ibagué']);
    for (final target in [
      find.text('La plata de Ibagué en 2026'),
      find.text(plataFuenteMessage),
      find.text(plataMayoresTitle),
      find.text('Ver el contrato en el SECOP'),
      find.text('Ibagué rural'),
    ]) {
      await reveal(tester, target);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('shows followed works refreshed when the app opens', (
    tester,
  ) async {
    store.obras = [const ObraSeguida.nueva(colegio)];
    api.onRefrescar = (_) async => [colegio];
    await pumpObras(tester);
    expect(api.refrescadas, [
      [colegio.id],
    ]);
    expect(find.text('Obras que sigues'), findsOneWidget);
    await reveal(tester, find.text(colegio.objeto));
    expect(find.text(colegio.objeto), findsOneWidget);
    await reveal(tester, find.text('Dejar de seguir'));
    await tester.tap(find.text('Dejar de seguir'));
    await tester.pumpAndSettle();
    expect(store.obras, isEmpty);
    expect(find.text('Obras que sigues'), findsNothing);
    await reveal(tester, find.text(obraDejadaMessage));
    expect(find.text(obraDejadaMessage), findsOneWidget);
  });

  testWidgets('says when there is no internet', (tester) async {
    api.onBuscar = (_, _) async => throw const ObrasOffline();
    await pumpObras(tester);
    await reveal(tester, find.text('Buscar obras'));
    await tester.enterText(find.byType(TextField).first, 'Cali');
    await reveal(tester, find.text('Buscar obras'));
    await tester.tap(find.text('Buscar obras'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text(obrasOfflineMessage));
    expect(find.text(obrasOfflineMessage), findsOneWidget);
  });

  testWidgets('five pills fit a 360 dp phone at Máxima', (tester) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    await pumpObras(tester, saved: {'mirador.text_size': 'max'});
    expect(tester.takeException(), isNull);
    expect(find.text(obrasTitle), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('revisar-modos'))).height,
      greaterThanOrEqualTo(44),
    );
    for (final choice in ['Empresa', 'Medicina', 'Clínica', 'Obra', 'Quejas']) {
      final label = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byKey(const ValueKey('revisar-modos')),
          matching: find.text(choice),
        ),
      );
      expect(label.didExceedMaxLines, isFalse, reason: '$choice is cut');
    }
  });

  group('progress', () {
    test('time passed is the share of the days between start and end', () {
      const obra = Obra(
        id: 'a',
        objeto: 'x',
        inicio: '2026-01-01',
        fin: '2026-01-11',
      );
      expect(obraTiempoPasado(obra, DateTime(2026, 1, 1)), 0);
      expect(obraTiempoPasado(obra, DateTime(2026, 1, 6)), 50);
      expect(obraTiempoPasado(obra, DateTime(2027)), 100);
      expect(obraTiempoPasado(obra, DateTime(2025)), 0);
      expect(
        obraTiempoPasado(const Obra(id: 'a', objeto: 'x'), DateTime(2026)),
        isNull,
      );
      expect(
        obraTiempoPasado(
          const Obra(
            id: 'a',
            objeto: 'x',
            inicio: '2026-02-01',
            fin: '2026-01-01',
          ),
          DateTime(2026),
        ),
        isNull,
      );
    });

    testWidgets('a paid work shows the ring and both bars', (tester) async {
      api.onBuscar = (_, _) async => [puente];
      await pumpObras(tester);
      await buscarCiudad(tester, 'Ibagué');
      await reveal(tester, find.byKey(const ValueKey('obra-ring')));
      expect(find.text('25%'), findsNWidgets(2));
      expect(find.bySemanticsLabel('25 % pagado'), findsOneWidget);
      expect(find.byKey(const ValueKey('obra-bar-plata')), findsOneWidget);
      expect(
        tester
            .getSize(
              find.descendant(
                of: find.byKey(const ValueKey('obra-bar-plata')),
                matching: find.byType(FractionallySizedBox),
              ),
            )
            .height,
        8,
      );
      expect(find.text('Plata pagada'), findsOneWidget);
      expect(find.text('Tiempo que ha pasado'), findsOneWidget);
      expect(find.textContaining('Le han pagado el 25 %.'), findsOneWidget);
    });

    testWidgets('a work with no value shows neither ring nor bars', (
      tester,
    ) async {
      api.onBuscar = (_, _) async => [
        const Obra(id: 'z', objeto: 'OBRA SIN VALOR', ciudad: 'Ibagué'),
      ];
      await pumpObras(tester);
      await buscarCiudad(tester, 'Ibagué');
      await reveal(tester, find.text('OBRA SIN VALOR'));
      expect(find.byKey(const ValueKey('obra-ring')), findsNothing);
      expect(find.byKey(const ValueKey('obra-bar-plata')), findsNothing);
    });
  });

  testWidgets('shows what changed in a followed work until it is seen', (
    tester,
  ) async {
    const antes = Obra(
      id: 'CO1.PCCNTR.1',
      objeto: 'CONSTRUCCIÓN DEL PUENTE PEATONAL DE LA CALLE 60',
      estado: 'Aprobado',
      valor: 1000000,
      pagado: 250000,
      fin: '2026-12-15',
    );
    store.obras = [const ObraSeguida.nueva(antes)];
    api.onRefrescar = (_) async => [puente];
    await pumpObras(tester);
    expect(find.text(obrasNovedadesMessage(1)), findsOneWidget);
    await reveal(
      tester,
      find.text('Estado: antes «Aprobado», ahora «En ejecución».'),
    );
    await listen(tester);
    expect(
      speaker.spoken.last,
      contains(
        'Novedades de ${puente.objeto}: Estado: antes «Aprobado», ahora '
        '«En ejecución».',
      ),
    );
    await reveal(tester, find.text('Ya lo vi'));
    await tester.tap(find.text('Ya lo vi'));
    await tester.pumpAndSettle();
    expect(find.text('Novedades'), findsNothing);
    expect(store.obras, [const ObraSeguida.nueva(puente)]);
  });

  testWidgets('shares a work as a link to its public page', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text('Compartir esta obra'));
    await tester.tap(find.text('Compartir esta obra'));
    await tester.pumpAndSettle();
    final text = await shareLinkFromSheet(tester, sharer);
    expect(text, contains(puente.objeto));
    expect(
      text.split('\n').last,
      'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1',
    );
    expect(sharer.shared, isEmpty);
  });

  testWidgets('shares the plata of the town with its year', (tester) async {
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (_) async => plataIbague;
    await pumpObras(tester);
    await buscarCiudad(tester, 'Ibagué');
    await reveal(tester, find.text('Compartir esta plata'));
    await tester.tap(find.text('Compartir esta plata'));
    await tester.pumpAndSettle();
    final text = await shareLinkFromSheet(tester, sharer);
    expect(text, contains('La plata de Ibagué en 2026'));
    expect(
      text.split('\n').last,
      'https://api-mirador.cerkya.com/ver/plata/Ibagu%C3%A9/2026',
    );
  });

  testWidgets('a work with its share button fits a 360 dp phone at Máxima', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final loader = FontLoader('Geist');
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
        loader.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await loader.load();
    });
    tester.view.physicalSize = const Size(720, 1600);
    api.onBuscar = (_, _) async => [puente];
    api.onPlata = (_) async => plataIbague;
    await pumpObras(tester, saved: {'mirador.text_size': 'max'});
    await reveal(tester, find.text('Municipio'));
    await tester.enterText(find.byType(TextField).first, 'Ibagué');
    await reveal(tester, find.text('Buscar obras'));
    await tester.tap(find.text('Buscar obras'));
    await tester.pumpAndSettle();
    for (final target in [
      find.text('Compartir esta plata'),
      find.text('Compartir esta obra'),
    ]) {
      await reveal(tester, target);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.text('Compartir esta obra'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Compartir enlace'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
