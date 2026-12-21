import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/mercado_copy.dart';
import 'package:mirador/src/mercado/mercado_cubit.dart';
import 'package:mirador/src/mercado/mercado_state.dart';

import 'fake_mercado_api.dart';

void main() {
  late FakeMercadoApi api;
  final hoy = DateTime(2026, 11, 30, 15);

  setUp(() => api = FakeMercadoApi());

  MercadoCubit build() => MercadoCubit(api, () => hoy);

  blocTest<MercadoCubit, MercadoState>(
    'loads the latest bulletin',
    build: () {
      api.onBoletin = () async => boletinDel('2026-11-30');
      return build();
    },
    act: (c) => c.load(),
    expect: () => [
      const MercadoState(status: MercadoStatus.loading),
      MercadoState(
        status: MercadoStatus.ready,
        boletin: boletinDel('2026-11-30'),
        ahora: hoy,
      ),
    ],
  );

  blocTest<MercadoCubit, MercadoState>(
    'reports an empty bulletin when nothing was imported yet',
    build: build,
    act: (c) => c.load(),
    expect: () => [
      const MercadoState(status: MercadoStatus.loading),
      MercadoState(status: MercadoStatus.empty, ahora: hoy),
    ],
  );

  blocTest<MercadoCubit, MercadoState>(
    'offline, shows the saved bulletin and says it is saved',
    build: () {
      api.onBoletin = () async =>
          throw MercadoOffline(guardado: boletinDel('2026-11-27'));
      return build();
    },
    act: (c) => c.load(),
    verify: (c) {
      expect(c.state.status, MercadoStatus.ready);
      expect(c.state.guardado, isTrue);
      expect(c.state.boletin, boletinDel('2026-11-27'));
      expect(c.state.spoken, contains(mercadoGuardadoMessage));
    },
  );

  blocTest<MercadoCubit, MercadoState>(
    'tells offline apart from a server failure',
    build: () {
      api.onBoletin = () async => throw const MercadoOffline();
      return build();
    },
    act: (c) => c.load(),
    expect: () => [
      const MercadoState(status: MercadoStatus.loading),
      const MercadoState(status: MercadoStatus.offline),
    ],
  );

  blocTest<MercadoCubit, MercadoState>(
    'reports a server failure',
    build: () {
      api.onBoletin = () async => throw const MercadoServerError();
      return build();
    },
    act: (c) => c.load(),
    expect: () => [
      const MercadoState(status: MercadoStatus.loading),
      const MercadoState(status: MercadoStatus.failure),
    ],
  );

  test('loadOnce does not fetch again once loaded', () async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    final cubit = build();
    await cubit.loadOnce();
    await cubit.loadOnce();
    expect(api.calls, 1);
    await cubit.close();
  });

  test('search filters by name ignoring case and accents', () async {
    api.onBoletin = () async => boletinDel('2026-11-30');
    final cubit = build();
    await cubit.load();
    cubit.search('  TOMÁTE ');
    expect(cubit.state.visibles, [tomate]);
    cubit.search('');
    expect(cubit.state.visibles, [tomate, papa, huevo]);
    await cubit.close();
  });

  group('spoken', () {
    test('reads the title and date label, then asks for a product', () async {
      api.onBoletin = () async => boletinDel('2026-11-30');
      final cubit = build();
      await cubit.load();
      expect(
        cubit.state.spoken,
        'Precios de Corabastos. Precios de hoy, lunes 30 de nov. '
        'Escribe un producto para oír su precio.',
      );
      await cubit.close();
    });

    test('reads at most three matches of a search', () async {
      api.onBoletin = () async => boletinDel('2026-11-30');
      final cubit = build();
      await cubit.load();
      cubit.search('a');
      expect(
        cubit.state.spoken,
        'Precios de Corabastos. Precios de hoy, lunes 30 de nov. '
        'Tomate milano: de 2.000 a 2.250 pesos la libra. '
        'Papa pastusa: 900 pesos la libra. '
        'Huevo rojo aa: 15.000 pesos por 30 unidades.',
      );
      await cubit.close();
    });

    test('says when nothing matches', () async {
      api.onBoletin = () async => boletinDel('2026-11-30');
      final cubit = build();
      await cubit.load();
      cubit.search('mango');
      expect(
        cubit.state.spoken,
        endsWith('No encontramos “mango” en el boletín.'),
      );
      await cubit.close();
    });
  });

  group('home screen widget', () {
    test('shows a fresh bulletin', () async {
      final widget = FakePreciosWidget();
      api.onBoletin = () async => boletinDel('2026-11-30');
      final cubit = MercadoCubit(api, () => hoy, widget: widget);
      await cubit.load();
      expect(widget.mostrados, [boletinDel('2026-11-30')]);
      await cubit.close();
    });

    test('shows the saved bulletin when offline', () async {
      final widget = FakePreciosWidget();
      api.onBoletin = () async =>
          throw MercadoOffline(guardado: boletinDel('2026-11-27'));
      final cubit = MercadoCubit(api, () => hoy, widget: widget);
      await cubit.load();
      expect(widget.mostrados, [boletinDel('2026-11-27')]);
      await cubit.close();
    });

    test('is left alone when there is nothing to show', () async {
      final widget = FakePreciosWidget();
      final cubit = MercadoCubit(api, () => hoy, widget: widget);
      await cubit.load();
      expect(widget.mostrados, isEmpty);
      await cubit.close();
    });

    test('a widget failure leaves the prices on screen', () async {
      final widget = FakePreciosWidget()..falla = StateError('x');
      api.onBoletin = () async => boletinDel('2026-11-30');
      final cubit = MercadoCubit(api, () => hoy, widget: widget);
      await cubit.load();
      expect(cubit.state.status, MercadoStatus.ready);
      expect(cubit.state.boletin, boletinDel('2026-11-30'));
      await cubit.close();
    });
  });
}
