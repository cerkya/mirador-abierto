import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/mercado_copy.dart';
import 'package:mirador/src/mercado/sipsa_cubit.dart';
import 'package:mirador/src/mercado/sipsa_state.dart';
import 'package:mirador/src/settings/municipio.dart';

import 'fake_mercado_api.dart';

class _Catalogo implements MunicipiosCatalog {
  static final municipios = Municipios.parse(
    File('assets/municipios.json').readAsStringSync(),
  );

  @override
  Future<Municipios> cargar() async => municipios;
}

Municipio _m(String codigo) => _Catalogo.municipios.porCodigo(codigo)!;

void main() {
  late FakeSipsaApi api;

  setUp(() {
    api = FakeSipsaApi();
    api.onMercados = () async => mercadosSipsa;
    api.onPrecios = (codigo) async => preciosSipsa(codigo, ['Plaza $codigo']);
  });

  SipsaCubit build() => SipsaCubit(api, _Catalogo());

  test('a town with its own market loads that town', () async {
    final cubit = build();
    await cubit.elegir(_m('05001'));
    expect(api.pedidos, ['05001']);
    expect(cubit.state.status, SipsaStatus.ready);
    expect(cubit.state.municipio, _m('05001'));
    expect(cubit.state.mercado, _m('05001'));
    expect(cubit.state.cercano, isFalse);
    expect(cubit.state.precios, preciosSipsa('05001', ['Plaza 05001']));
    await cubit.close();
  });

  test('a town without a market loads the nearest market town', () async {
    final cubit = build();
    await cubit.elegir(_m('15238'));
    expect(api.pedidos, ['15001']);
    expect(cubit.state.municipio, _m('15238'));
    expect(cubit.state.mercado, _m('15001'));
    expect(cubit.state.cercano, isTrue);
    expect(
      cubit.state.spoken,
      contains(
        'Duitama no tiene mercado mayorista en el SIPSA. '
        'Te mostramos Tunja, el más cercano.',
      ),
    );
    await cubit.close();
  });

  test('the nearest market town can be Bogotá, read from the SIPSA', () async {
    final cubit = build();
    await cubit.elegir(_m('25754'));
    expect(api.pedidos, ['11001']);
    expect(cubit.state.mercado, Municipio.bogota);
    await cubit.close();
  });

  test('loads each town once and again when the town changes', () async {
    final cubit = build();
    await cubit.elegir(_m('05001'));
    await cubit.elegir(_m('05001'));
    expect(api.pedidos, ['05001']);
    await cubit.elegir(_m('15238'));
    expect(api.pedidos, ['05001', '15001']);
    expect(cubit.state.municipio, _m('15238'));
    await cubit.close();
  });

  test('an answer for a town no longer chosen is dropped', () async {
    final medellin = Completer<void>();
    api.onPrecios = (codigo) async {
      if (codigo == '05001') await medellin.future;
      return preciosSipsa(codigo, ['Plaza $codigo']);
    };
    final cubit = build();
    final primera = cubit.elegir(_m('05001'));
    await Future<void>.delayed(Duration.zero);
    await cubit.elegir(_m('15238'));
    medellin.complete();
    await primera;
    expect(cubit.state.municipio, _m('15238'));
    expect(cubit.state.precios?.municipioId, '15001');
    await cubit.close();
  });

  test('no prices for the market town is empty', () async {
    api.onPrecios = (_) async => null;
    final cubit = build();
    await cubit.elegir(_m('15238'));
    expect(cubit.state.status, SipsaStatus.empty);
    expect(
      cubit.state.spoken,
      'Duitama no tiene mercado mayorista en el SIPSA. '
      'Te mostramos Tunja, el más cercano. '
      'No hay precios recientes del DANE - SIPSA para Tunja. '
      'Intenta más tarde.',
    );
    await cubit.close();
  });

  test('offline with nothing saved says offline', () async {
    api.onMercados = () async => throw const MercadoOffline();
    final cubit = build();
    await cubit.elegir(_m('15238'));
    expect(cubit.state.status, SipsaStatus.offline);
    expect(cubit.state.spoken, mercadoOfflineMessage);
    await cubit.close();
  });

  test('a server error with nothing saved is a failure', () async {
    api.onPrecios = (_) async => throw const MercadoServerError();
    final cubit = build();
    await cubit.elegir(_m('05001'));
    expect(cubit.state.status, SipsaStatus.failure);
    await cubit.close();
  });

  test('offline, shows the saved prices of the town market', () async {
    api.onMercados = () async => throw const MercadoOffline();
    api.onPrecios = (_) async => throw const MercadoOffline();
    api.mercadosGuardadosValue = mercadosSipsa;
    api.preciosGuardadosValue['15001'] = preciosSipsa('15001', ['Tunja']);
    final cubit = build();
    await cubit.elegir(_m('15238'));
    expect(cubit.state.status, SipsaStatus.ready);
    expect(cubit.state.guardado, isTrue);
    expect(cubit.state.mercado, _m('15001'));
    expect(cubit.state.precios, preciosSipsa('15001', ['Tunja']));
    expect(cubit.state.spoken, contains(mercadoGuardadoMessage));
    await cubit.close();
  });

  test('retry loads the same town again', () async {
    api.onMercados = () async => throw const MercadoOffline();
    final cubit = build();
    await cubit.elegir(_m('05001'));
    api.onMercados = () async => mercadosSipsa;
    await cubit.load();
    expect(cubit.state.status, SipsaStatus.ready);
    expect(api.mercadosCalls, 2);
    await cubit.close();
  });

  test('search filters each market by product, ignoring accents', () async {
    final cubit = build();
    await cubit.elegir(_m('76001'));
    cubit.search('CEBÓLLA');
    expect(cubit.state.plazas, hasLength(1));
    expect(cubit.state.plazas.single.items, [cebolla]);
    cubit.search('zzz');
    expect(cubit.state.plazas.single.items, isEmpty);
    await cubit.close();
  });

  test(
    'a stale mercados answer for a previous town never reaches prices',
    () async {
      final pendiente = Completer<void>();
      var llamadas = 0;
      api.onMercados = () async {
        if (llamadas++ == 0) await pendiente.future;
        return mercadosSipsa;
      };
      final cubit = build();
      final primera = cubit.elegir(_m('05001'));
      await Future<void>.delayed(Duration.zero);
      await cubit.elegir(_m('15238'));
      pendiente.complete();
      await primera;
      expect(api.pedidos, ['15001']);
      expect(cubit.state.municipio, _m('15238'));
      expect(cubit.state.status, SipsaStatus.ready);
      await cubit.close();
    },
  );

  test('no markets anywhere is an empty state without a market name', () async {
    api.onMercados = () async => const [];
    final cubit = build();
    await cubit.elegir(_m('05001'));
    expect(cubit.state.status, SipsaStatus.empty);
    expect(cubit.state.mercado, isNull);
    expect(
      cubit.state.spoken,
      'No hay precios recientes del DANE - SIPSA. Intenta más tarde.',
    );
    await cubit.close();
  });
}
